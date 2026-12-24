//
//  MainView.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//
//  The game screen's state and layout shell. The HUD and activity-stage
//  subviews live in MainView+Subviews.swift; exercise serving, scoring, and
//  lesson coordination live in MainView+GameLogic.swift.
//

import SwiftUI
import SwiftData
import AVFoundation

struct MainView: View {
    // MARK: - Data & Settings
    @Environment(\.modelContext) var modelContext
    @Environment(\.scenePhase) var scenePhase
    @AppStorage("points") var points: Int = 0
    @AppStorage("pointsPerCorrectAnswer") var pointsPerCorrectAnswer: Int = 50
    @AppStorage("gameDifficulty") var gameDifficulty: String = PlayDifficulty.auto.rawValue
    @AppStorage("spellingInput") var spellingInputRaw: String = SpellingInput.migratedDefault
    @AppStorage("reviewAIModules") var reviewAIModules = true
    @AppStorage("selectedLanguageForGuessing") var selectedLanguageForGuessing: String = "en-US"
    /// Child-level high-water mark: the longest word ever spelled cleanly
    /// (≤1 hint) in a hard exercise. A ratchet that survives Start Over and
    /// module deletion so the child keeps their level; only the explicit
    /// "Reset child's level" control in Settings lowers it.
    @AppStorage("childLevelHighWaterMark") var childLevelHighWaterMark = 0

    /// When set, the activity loop only picks exercises from this module and
    /// ignores the global difficulty/drag-mode settings. Used by the
    /// "Practice this set" entry point from a module's detail screen.
    var restrictedModule: QuizModule? = nil
    /// When provided, the HUD shows a close button (instead of the settings
    /// gear) that calls this handler to dismiss the practice session.
    var onClose: (() -> Void)? = nil

    var selectedDifficulty: PlayDifficulty {
        PlayDifficulty(rawValue: gameDifficulty) ?? .all
    }

    func matchesGameSettings(_ exercise: QuizExercise) -> Bool {
        // In restricted-practice mode, accept every exercise in the module
        // regardless of the global difficulty so the user can actually run
        // through the set they picked.
        if restrictedModule != nil { return true }

        // Hard exercises (keyboard + drag-and-drop) share a single pool — the
        // spelling-input setting only changes how they're *rendered* (see
        // `activityStage`), not which exercises are eligible.
        return selectedDifficulty.includes(exercise.questionFormat.exerciseTypeRaw)
    }

    @Query(sort: \QuizModule.order) var modules: [QuizModule]
    @Query var exercises: [QuizExercise]

    /// The modules the activity loop should pick from — either the single
    /// restricted module or all lesson-enabled modules in display order.
    var activeModules: [QuizModule] {
        if let restrictedModule { return [restrictedModule] }
        return modules.filter { $0.includeInLessons && $0.isApproved }
    }

    // MARK: - View State
    @State var scoreForActivity: Int? = nil
    @State var currentExercise: QuizExercise? = nil
    @State var currentModuleIndex: Int = 0
    @State var childID: UUID = UUID() // Forces view recreation
    @State var showRewardSheet: Bool = false
    @State var showSuccess: Bool = false
    /// Shows a brief "turn up the volume" banner when the device volume is
    /// too low to hear the word audio.
    @State var showVolumeWarning: Bool = false
    /// True while the current typing activity is in guided teaching mode —
    /// hides the HUD hint button (the whole word is already ghosted then).
    @State var isTeachingActive: Bool = false
    /// Mix mode's coin flip for the current word — re-rolled per new exercise
    /// (but kept on "Try Again" so the retry uses the same input style).
    @State var mixUsesDrag: Bool = false
    /// Session history for the adaptive engine (Auto difficulty).
    @State var sessionSignals = SessionSignals()
    /// Auto mode tops up content with one background AI generation per
    /// session at most, whether or not it succeeds.
    @State var didAttemptAutoGeneration = false
    /// The current serve is a challenge (everything mastered — hardest
    /// exercise type with the picture hidden). Drives the HUD chip and the
    /// typing views' picture hiding.
    @State var isChallengeServe = false
    /// The exercise whose mini-lesson is being played full-screen. Set when a
    /// typing activity posts `.lessonSuggested` for the current word.
    @State var lessonExercise: QuizExercise? = nil
    /// One-shot: after a mini-lesson, re-serve the same word as drag & drop
    /// (the easier input) so the lesson converts into an immediate win.
    @State var forceDragOnce = false
    /// The app was backgrounded mid-word, so the word must be swapped before
    /// play resumes — otherwise a child can say the word to speech-to-text in
    /// another app and copy the spelling. See `replaceWordIfNeeded()`.
    @State var needsWordReplacement = false
    /// The parent challenge, or the settings flow behind it, is covering the game.
    @State var isParentAreaOpen = false

    /// Auto difficulty is active (restricted practice always uses its own set).
    var isAutoMode: Bool {
        selectedDifficulty == .auto && restrictedModule == nil
    }

    var spellingInput: SpellingInput {
        SpellingInput(rawValue: spellingInputRaw) ?? .keyboard
    }

    /// Whether the current hard exercise renders as drag & drop or keyboard.
    var useDragForCurrentExercise: Bool {
        if forceDragOnce { return true }
        switch spellingInput {
        case .dragAndDrop: return true
        case .keyboard: return false
        case .mix: return mixUsesDrag
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // 1. Global Background - Use exercise gradient when exercise is active, otherwise use Sleep Theme
                if currentExercise != nil {
                    // Warm brown gradient for exercises
                    LinearGradient(
                        colors: [Color(hex: "3E2723"), Color(hex: "1B0000")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .ignoresSafeArea()
                } else {
                    // Sleep Theme for empty states
                    RadialGradient(
                        gradient: Gradient(colors: [SleepTheme.backgroundTop, SleepTheme.backgroundBottom]),
                        center: .center,
                        startRadius: 2,
                        endRadius: 650
                    )
                    .ignoresSafeArea()
                }

                VStack(spacing: 0) {
                    // 2. Top HUD (Score & Settings)
                    gameHUD

                    if hintAvailable {
                        hintRow
                    }

                    if showVolumeWarning {
                        volumeWarningBanner
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    Spacer()

                    // 3. Main Activity Stage
                    activityStage

                    Spacer()

                    // 4. Bottom Control Bar (Next/Retry). Hidden while the
                    // success overlay is up so the dim doesn't reveal a second
                    // (non-neon) green Next button behind the bright one.
                    controlBar
                        .padding(.bottom, 20)
                        .opacity(showSuccess ? 0 : 1)
                        .allowsHitTesting(!showSuccess)
                }

                // 5. Full-screen success overlay (covers HUD + control bar).
                // Stays up until the user taps the embedded Next button.
                if showSuccess {
                    SuccessOverlay(
                        earnedPoints: scoreForActivity ?? 0,
                        basePoints: pointsPerCorrectAnswer
                    ) {
                        withAnimation(.easeIn(duration: 0.25)) {
                            showSuccess = false
                        }
                        generateNewActivity()
                    }
                    .transition(.opacity)
                }
            }
            // Don't let the keyboard's safe area compress this layout: the
            // typing activity reserves exactly the keyboard's overlap itself.
            // Without this, the whole VStack (including the invisible control
            // bar placeholder) gets shoved above the keyboard, wasting ~100pt
            // and shrinking the exercise image.
            .ignoresSafeArea(.keyboard)
            .onAppear {
                purgeLegacyLetterExercises()
                // Only generate if we haven't already (preserves state on tab switch)
                if currentExercise == nil {
                    generateNewActivity()
                }
                checkVolumeLevel()
            }
            .onChange(of: modules) {
                if currentExercise == nil && !modules.isEmpty {
                    generateNewActivity()
                }
            }
            .onChange(of: gameDifficulty) { _, _ in
                generateNewActivity()
            }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .background: noteAppLeft()
                case .active: replaceWordIfNeeded()
                default: break // .inactive also fires for Control Center etc.
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .protectedLinkOpened)) { _ in
                isParentAreaOpen = true
            }
            .onReceive(NotificationCenter.default.publisher(for: .protectedLinkClosed)) { _ in
                isParentAreaOpen = false
                replaceWordIfNeeded()
            }
            .onReceive(NotificationCenter.default.publisher(for: .teachingDidStart)) { _ in
                withAnimation(.easeOut(duration: 0.25)) {
                    isTeachingActive = true
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .lessonSuggested)) { note in
                // Both the main game and a restricted-practice cover are
                // MainViews — only the one serving this exercise responds.
                guard let suggested = note.object as? QuizExercise,
                      suggested === currentExercise else { return }
                lessonExercise = suggested
            }
            .sheet(isPresented: $showRewardSheet, onDismiss: replaceWordIfNeeded) {
                RewardView()
            }
            .fullScreenCover(item: $lessonExercise, onDismiss: handleLessonFinished) { exercise in
                MiniLessonView(exercise: exercise) {
                    lessonExercise = nil
                }
            }
        }
    }
}

// MARK: - Preview
#Preview {
    // Note: This preview might crash if you don't set up the ModelContainer
    // inside the preview, but the UI structure will be visible.
    MainView()
}
