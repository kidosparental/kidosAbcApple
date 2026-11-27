//
//  MainView.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import SwiftUI
import SwiftData
import AVFoundation

// Make sure SleepTheme is available (from the previous code snippet).
// If you didn't paste the previous code, let me know!

struct MainView: View {
    // MARK: - Data & Settings
    @Environment(\.modelContext) private var modelContext
    @AppStorage("points") private var points: Int = 0
    @AppStorage("pointsPerCorrectAnswer") private var pointsPerCorrectAnswer: Int = 50
    @AppStorage("gameDifficulty") private var gameDifficulty: String = PlayDifficulty.auto.rawValue
    @AppStorage("spellingInput") private var spellingInputRaw: String = SpellingInput.migratedDefault
    @AppStorage("reviewAIModules") private var reviewAIModules = true
    @AppStorage("selectedLanguageForGuessing") private var selectedLanguageForGuessing: String = "en-US"
    /// Child-level high-water mark: the longest word ever spelled cleanly
    /// (≤1 hint) in a hard exercise. A ratchet that survives Start Over and
    /// module deletion so the child keeps their level; only the explicit
    /// "Reset child's level" control in Settings lowers it.
    @AppStorage("childLevelHighWaterMark") private var childLevelHighWaterMark = 0

    /// When set, the activity loop only picks exercises from this module and
    /// ignores the global difficulty/drag-mode settings. Used by the
    /// "Practice this set" entry point from a module's detail screen.
    var restrictedModule: QuizModule? = nil
    /// When provided, the HUD shows a close button (instead of the settings
    /// gear) that calls this handler to dismiss the practice session.
    var onClose: (() -> Void)? = nil

    private var selectedDifficulty: PlayDifficulty {
        PlayDifficulty(rawValue: gameDifficulty) ?? .all
    }

    private func matchesGameSettings(_ exercise: QuizExercise) -> Bool {
        // In restricted-practice mode, accept every exercise in the module
        // regardless of the global difficulty so the user can actually run
        // through the set they picked.
        if restrictedModule != nil { return true }

        // Hard exercises (keyboard + drag-and-drop) share a single pool — the
        // spelling-input setting only changes how they're *rendered* (see
        // `activityStage`), not which exercises are eligible.
        return selectedDifficulty.includes(exercise.questionFormat.exerciseTypeRaw)
    }

    @Query(sort: \QuizModule.order) private var modules: [QuizModule]
    @Query private var exercises: [QuizExercise]

    /// The modules the activity loop should pick from — either the single
    /// restricted module or all lesson-enabled modules in display order.
    private var activeModules: [QuizModule] {
        if let restrictedModule { return [restrictedModule] }
        return modules.filter { $0.includeInLessons && $0.isApproved }
    }

    // MARK: - View State
    @State private var scoreForActivity: Int? = nil
    @State private var activityType = 0
    @State private var currentExercise: QuizExercise? = nil
    @State private var currentModuleIndex: Int = 0
    @State private var childID: UUID = UUID() // Forces view recreation
    @State private var showRewardSheet: Bool = false
    @State private var showSuccess: Bool = false
    /// Shows a brief "turn up the volume" banner when the device volume is
    /// too low to hear the word audio.
    @State private var showVolumeWarning: Bool = false
    /// True while the current typing activity is in guided teaching mode —
    /// hides the HUD hint button (the whole word is already ghosted then).
    @State private var isTeachingActive: Bool = false
    /// Mix mode's coin flip for the current word — re-rolled per new exercise
    /// (but kept on "Try Again" so the retry uses the same input style).
    @State private var mixUsesDrag: Bool = false
    /// Session history for the adaptive engine (Auto difficulty).
    @State private var sessionSignals = SessionSignals()
    /// Auto mode tops up content with one background AI generation per
    /// session at most, whether or not it succeeds.
    @State private var didAttemptAutoGeneration = false
    /// The current serve is a challenge (everything mastered — hardest
    /// exercise type with the picture hidden). Drives the HUD chip and the
    /// typing views' picture hiding.
    @State private var isChallengeServe = false
    /// The exercise whose mini-lesson is being played full-screen. Set when a
    /// typing activity posts `.lessonSuggested` for the current word.
    @State private var lessonExercise: QuizExercise? = nil
    /// One-shot: after a mini-lesson, re-serve the same word as drag & drop
    /// (the easier input) so the lesson converts into an immediate win.
    @State private var forceDragOnce = false

    /// Auto difficulty is active (restricted practice always uses its own set).
    private var isAutoMode: Bool {
        selectedDifficulty == .auto && restrictedModule == nil
    }

    private var spellingInput: SpellingInput {
        SpellingInput(rawValue: spellingInputRaw) ?? .keyboard
    }

    /// Whether the current hard exercise renders as drag & drop or keyboard.
    private var useDragForCurrentExercise: Bool {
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
            .sheet(isPresented: $showRewardSheet) {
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

// MARK: - Subviews
extension MainView {
    
    // The Top Bar
    var gameHUD: some View {
        HStack {
            // Points / Wallet Button
            Button(action: { showRewardSheet = true }) {
                HStack(spacing: 8) {
                    Image(systemName: "star.fill")
                        .foregroundStyle(.yellow)
                    Text("\(points)")
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .foregroundStyle(SleepTheme.textPrimary)
                        .monospacedDigit()
                        // Roll the digits when the total changes so kids see
                        // the number tick up after each word.
                        .contentTransition(.numericText(value: Double(points)))
                        .animation(.easeOut(duration: 0.6), value: points)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 16)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
                .shadow(radius: 5)
            }

            Spacer()
            
            // Module Progress Indicator with Progress Bar
            if !activeModules.isEmpty, let currentModule = currentModule {
                VStack(spacing: 4) {
                    HStack(spacing: 8) {
                        Text(currentModule.title)
                            .font(.caption2)
                            .foregroundStyle(SleepTheme.textSecondary)
                            .lineLimit(1)

                        if isAutoMode {
                            if isChallengeServe {
                                Label("Challenge", systemImage: "flame.fill")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.orange)
                            } else {
                                Label("Auto", systemImage: "wand.and.stars")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundStyle(SleepTheme.textPrimary)
                            }
                        } else {
                            Text("Module \(currentModuleIndex + 1)/\(activeModules.count)")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundStyle(SleepTheme.textPrimary)
                        }
                    }

                    // Progress bar. Auto mode shows overall mastery (a bar
                    // that only ever grows — momentum, not pressure); fixed
                    // difficulties show the current module's completion.
                    if currentExercise != nil {
                        let now = Date()
                        let filtered = isAutoMode
                            ? activeModules.flatMap { $0.exercises }
                            : currentModule.exercises.filter { matchesGameSettings($0) }
                        let completed = isAutoMode
                            ? filtered.filter { $0.isMastered(asOf: now) }.count
                            : filtered.filter { isExerciseCompleted($0) }.count
                        let total = filtered.count
                        let progress = total > 0 ? Double(completed) / Double(total) : 0

                        HStack(spacing: 4) {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    // Background
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(Color.white.opacity(0.2))
                                    
                                    // Progress
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(Color.green)
                                        .frame(width: geo.size.width * progress)
                                }
                            }
                            .frame(height: 4)
                            
                            Text("\(completed)/\(total)")
                                .font(.system(size: 9))
                                .fontWeight(.bold)
                                .foregroundStyle(SleepTheme.textPrimary)
                                .monospacedDigit()
                        }
                    }
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
                .shadow(radius: 5)
                .frame(maxWidth: 200)
            }
            
            Spacer()

            // Right side: either a close button (restricted practice mode) or
            // the protected settings gear.
            if let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.title2)
                        .foregroundStyle(SleepTheme.textSecondary)
                        .frame(width: 24, height: 24)
                        .padding(10)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }
            } else {
                ProtectedLink {
                    Image(systemName: "gearshape.fill")
                        .font(.title2)
                        .foregroundStyle(SleepTheme.textSecondary)
                        .frame(width: 24, height: 24)
                        .padding(10)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                } destination: {
                    SettingsView()
                }
            }
        }
        .padding(.horizontal)
        .padding(.top)
    }

    /// Hint bulb on its own row directly under the HUD, trailing-aligned so
    /// it lines up with the settings gear / close button above it.
    var hintRow: some View {
        HStack {
            Spacer()
            Button {
                NotificationCenter.default.post(name: .hintRequested, object: nil)
            } label: {
                // Fixed frame matches the gear/close icons exactly — the
                // lightbulb glyph is narrower, and without this its circle
                // comes out smaller and slightly off-center from theirs.
                Image(systemName: "lightbulb.fill")
                    .font(.title2)
                    .foregroundStyle(.yellow)
                    .frame(width: 24, height: 24)
                    .padding(10)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }

    /// The HUD hint bulb only applies to the two typing activities, and goes
    /// away while the success overlay is up or guided teaching has taken over.
    private var hintAvailable: Bool {
        guard let exercise = currentExercise, !showSuccess, !isTeachingActive else { return false }
        switch exercise.questionFormat.exerciseTypeRaw {
        case .keyboard, .dragAndDrop: return true
        default: return false
        }
    }
    
    // The Center Area
    var activityStage: some View {
        ZStack {
            if let exercise = currentExercise {
                // Show the appropriate activity based on exercise type
                Group {
                    switch exercise.questionFormat.exerciseTypeRaw {
                    case .keyboard, .dragAndDrop:
                        // Hard exercises share one pool; the spelling-input
                        // setting picks the input style at render time
                        // regardless of how the exercise was stored.
                        if useDragForCurrentExercise {
                            DragAndDropTypingView(exercise: exercise, isChallenge: isChallengeServe) { outcome in
                                handleActivityCompletion(outcome)
                            }
                        } else {
                            KeyboardTypingView(exercise: exercise, isChallenge: isChallengeServe) { outcome in
                                handleActivityCompletion(outcome)
                            }
                        }
                    case .audioToLetter:
                        // Legacy decode-only case — stored instances are
                        // purged at launch, so this never serves.
                        Color.clear
                    case .wordToPicture:
                        WordToPictureView(exercise: exercise) { outcome in
                            handleActivityCompletion(outcome)
                        }
                    }
                }
                .id(childID) // Force redraw when ID changes
                
            } else {
                // Empty State
                VStack(spacing: 15) {
                    if activeModules.isEmpty || !hasAnyMatchingExercises {
                        Image(systemName: "books.vertical.fill")
                            .font(.system(size: 50))
                            .foregroundStyle(SleepTheme.textSecondary)
                        Text("No exercises ready yet.")
                            .font(.headline)
                            .foregroundStyle(SleepTheme.textPrimary)
                        Text(activeModules.isEmpty
                             ? "Add some exercises in Settings."
                             : "Your modules have no exercises for the current game difficulty. Add exercises or change the difficulty in Settings.")
                            .font(.caption)
                            .foregroundStyle(SleepTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    } else if currentModuleIndex >= activeModules.count {
                        // All modules completed!
                        Image(systemName: "star.circle.fill")
                            .font(.system(size: 60))
                            .foregroundStyle(.yellow)
                        Text(restrictedModule == nil ? "All Modules Completed! 🎉" : "Set Completed! 🎉")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(SleepTheme.textPrimary)
                        if restrictedModule == nil {
                            Text("You've finished all \(activeModules.count) modules!")
                                .font(.caption)
                                .foregroundStyle(SleepTheme.textSecondary)
                        } else if let module = restrictedModule {
                            Text("You've finished \"\(module.title)\".")
                                .font(.caption)
                                .foregroundStyle(SleepTheme.textSecondary)
                        }

                        Button {
                            resetProgress()
                        } label: {
                            Text("Start Over")
                        }
                        .buttonStyle(KidosActionButtonStyle(color: .green))
                        .padding(.top, 8)
                    } else {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 50))
                            .foregroundStyle(.green)
                        Text("Module Complete!")
                            .font(.headline)
                            .foregroundStyle(SleepTheme.textPrimary)
                        if let module = currentModule {
                            Text("\(module.title)")
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundStyle(SleepTheme.textPrimary)
                        }
                    }
                }
                .padding(40)
                .background(.ultraThinMaterial)
                .cornerRadius(20)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal)
    }
    
    // The Bottom Bar
        var controlBar: some View {
            HStack {
                if let score = scoreForActivity {
                    if score == 0 {
                        // RETRY Button
                        actionButton(
                            icon: "arrow.counterclockwise",
                            color: .orange,
                            label: "Try Again"
                        ) {
                            // Just reset the ID, don't change the word
                            childID = UUID()
                            scoreForActivity = nil
                            isTeachingActive = false
                        }
                    } else {
                        // NEXT Button
                        actionButton(
                            icon: "play.fill",
                            color: .green,
                            label: "Next Exercise"
                        ) {
                            generateNewActivity()
                        }
                    }
                } else {
                    // INVISIBLE PLACEHOLDER
                    // We render the button but hide it. This reserves the exact
                    // pixel height of the button so the layout doesn't jump
                    // when the real button appears.
                    actionButton(
                        icon: "play.fill",
                        color: .green,
                        label: "Next Exercise"
                    ) { }
                    .hidden() // Makes it invisible
                    .allowsHitTesting(false) // Ensures it cannot be clicked
                }
            }
            .animation(.spring(), value: scoreForActivity)
            .padding(.horizontal)
        }
    
    // Small glanceable banner shown when the device volume is too low to
    // hear the word audio. Icon-forward so pre-readers get the message too.
    var volumeWarningBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "speaker.slash.fill")
                .foregroundStyle(.orange)
            Text("Turn up the volume!")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(SleepTheme.textPrimary)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 16)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .overlay(
            Capsule().stroke(Color.orange.opacity(0.4), lineWidth: 1)
        )
        .shadow(radius: 5)
        .padding(.top, 10)
    }

    /// Flashes the volume banner for a few seconds if the system output
    /// volume is so low the word audio would be inaudible.
    func checkVolumeLevel() {
        guard AVAudioSession.sharedInstance().outputVolume < 0.15 else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            showVolumeWarning = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            withAnimation(.easeOut(duration: 0.3)) {
                showVolumeWarning = false
            }
        }
    }

    // Helper for consistent buttons — styling lives in KidosActionButtonStyle.
    func actionButton(icon: String, color: Color, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(label)
                Image(systemName: icon)
            }
        }
        .buttonStyle(KidosActionButtonStyle(color: color))
        .transition(.scale.combined(with: .opacity))
    }
}

// MARK: - Logic
extension MainView {
    
    func handleActivityCompletion(_ outcome: ActivityOutcome) {
        let score = outcome.score
        scoreForActivity = score

        // Record the attempt in the exercise
        if let exercise = currentExercise {
            // Feed the adaptive engine: how clean was this solve, and did
            // this session just get rough?
            exercise.lastHintCount = outcome.hintPresses
            sessionSignals.recordCompletion(
                answer: exercise.answer ?? "",
                wasStruggle: outcome.wasStruggle
            )

            if score > 0 {
                exercise.recordCorrectAttempt()

                // A solve without guided teaching clears the lesson
                // escalation history — the word is back on track.
                if !outcome.usedTeaching {
                    exercise.teachingCount = 0
                }

                // Ratchet the child-level high-water mark on a clean hard
                // solve. Never lowers — see the property's doc comment.
                let type = exercise.questionFormat.exerciseTypeRaw
                if (type == .keyboard || type == .dragAndDrop),
                   outcome.hintPresses <= 1,
                   let answer = exercise.answer,
                   answer.count > childLevelHighWaterMark {
                    childLevelHighWaterMark = answer.count
                }

                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)
                // `score` is the points the activity decided to award. For
                // multiple-choice this is the full `pointsPerCorrectAnswer`;
                // for typing it may be reduced by hints used on this word.
                points += score

                // Force every window to end editing so any keyboard from the
                // typing activity is gone before the success overlay shows
                // (the system keyboard renders in its own window above
                // SwiftUI, so just dimming isn't enough).
                UIApplication.shared.connectedScenes
                    .compactMap { $0 as? UIWindowScene }
                    .flatMap { $0.windows }
                    .forEach { $0.endEditing(true) }

                // Show full-screen success overlay. It stays up until the
                // user taps its embedded "Next Exercise" button.
                withAnimation(.easeOut(duration: 0.25)) {
                    showSuccess = true
                }
            } else {
                exercise.recordIncorrectAttempt()
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.error)
            }
        }
    }

    /// After a mini-lesson: treat the word as a fresh start (next struggle
    /// gets inline teaching again before another lesson) and re-serve the
    /// SAME word as drag & drop so the lesson becomes an immediate win.
    private func handleLessonFinished() {
        guard let exercise = currentExercise else { return }
        exercise.teachingCount = 0
        forceDragOnce = true
        // A lesson can fire on a challenge serve (hidden picture). The
        // re-serve is meant as an easy win, and the lesson just revealed the
        // picture — so show it here rather than spelling from audio alone.
        isChallengeServe = false
        scoreForActivity = nil
        isTeachingActive = false
        childID = UUID()
    }

    func generateNewActivity() {
        if isAutoMode {
            generateAutoActivity()
            return
        }

        let pool = activeModules
        guard !pool.isEmpty else {
            currentExercise = nil
            scoreForActivity = nil
            return
        }

        // Find the first module that still has incomplete exercises matching
        // the active settings.
        var foundModule = false
        for (index, module) in pool.enumerated() {
            if hasIncompleteExercises(in: module) {
                currentModuleIndex = index
                foundModule = true
                break
            }
        }

        if !foundModule {
            currentModuleIndex = pool.count
            currentExercise = nil
            scoreForActivity = nil
            return
        }

        guard currentModuleIndex < pool.count else {
            currentExercise = nil
            scoreForActivity = nil
            return
        }

        let currentModule = pool[currentModuleIndex]

        let incompleteExercises = currentModule.exercises.filter {
            !isExerciseCompleted($0) && matchesGameSettings($0)
        }

        if let exercise = incompleteExercises.randomElement() {
            withAnimation {
                scoreForActivity = nil
                currentExercise = exercise
                childID = UUID()
                isTeachingActive = false
                isChallengeServe = false
                forceDragOnce = false
                mixUsesDrag = Bool.random()
            }
        } else {
            currentExercise = nil
            scoreForActivity = nil
        }
    }
    
    /// Auto mode: let the adaptive engine pick the next exercise. The engine
    /// never reaches a terminal "all done" state — when everything is
    /// mastered it recycles old words as gentle review.
    private func generateAutoActivity() {
        // Flatten every exercise with a usable answer, remembering where each
        // one came from so the pick maps back to a model + HUD module index.
        var flat: [(exercise: QuizExercise, moduleIndex: Int)] = []
        var snapshots: [ExerciseSnapshot] = []
        for (moduleIndex, module) in activeModules.enumerated() {
            for (position, exercise) in module.exercises.enumerated() {
                guard let answer = exercise.answer, !answer.isEmpty,
                      exercise.questionFormat.exerciseTypeRaw != .audioToLetter else { continue }
                snapshots.append(ExerciseSnapshot(
                    index: flat.count,
                    answer: answer,
                    type: exercise.questionFormat.exerciseTypeRaw,
                    moduleOrder: module.order,
                    positionInModule: position,
                    correctAttempts: exercise.correctAttempts,
                    incorrectAttempts: exercise.incorrectAttempts,
                    consecutiveCorrect: exercise.consecutiveCorrect,
                    lastHintCount: exercise.lastHintCount,
                    lastAttemptAt: exercise.lastAttemptAt,
                    lastCorrectAt: exercise.lastCorrectAt
                ))
                flat.append((exercise, moduleIndex))
            }
        }

        let now = Date()
        maybePregenerateWordSet(snapshots: snapshots, now: now)

        var rng = SystemRandomNumberGenerator()
        guard let decision = AdaptiveEngine.nextExercise(
            from: snapshots, signals: sessionSignals, now: now,
            highWaterMark: childLevelHighWaterMark, rng: &rng
        ) else {
            currentExercise = nil
            scoreForActivity = nil
            return
        }

        let picked = flat[decision.index]
        // A confidence word means the rough patch was acknowledged — start
        // counting struggles fresh so the guard doesn't fire forever.
        if decision.reason == .confidence {
            sessionSignals.recentStruggles.removeAll()
        }
        sessionSignals.recordServe(
            answer: picked.exercise.answer ?? "",
            type: picked.exercise.questionFormat.exerciseTypeRaw
        )

        withAnimation {
            scoreForActivity = nil
            currentModuleIndex = picked.moduleIndex
            currentExercise = picked.exercise
            childID = UUID()
            isTeachingActive = false
            isChallengeServe = decision.reason == .challenge
            forceDragOnce = false
            mixUsesDrag = Bool.random()
        }
    }

    /// Auto mode keeps content ahead of the child: when fewer than 10
    /// unmastered exercises remain, quietly make one AI word set in the
    /// background (pending parent review unless review is off). At most one
    /// attempt per session, and never blocks play.
    private func maybePregenerateWordSet(snapshots: [ExerciseSnapshot], now: Date) {
        guard !didAttemptAutoGeneration else { return }
        guard snapshots.filter({ !$0.isMastered(asOf: now) }).count < 10 else { return }
        if #available(iOS 26.0, *) {
            guard ModuleGenerator.isAvailable else { return }
            didAttemptAutoGeneration = true
            let language = selectedLanguageForGuessing
            let approved = !reviewAIModules
            let allModules = modules
            let mark = childLevelHighWaterMark
            Task {
                // Best-effort: a failure just means no new set this session.
                try? await ModuleGenerator.generateWordSet(
                    theme: nil,
                    modules: allModules,
                    languageCode: language,
                    approved: approved,
                    highWaterMark: mark,
                    in: modelContext
                )
            }
        }
    }

    /// True when the active modules contain at least one exercise matching the
    /// current game settings — completed or not. When false, the "completed"
    /// celebration would be misleading (there was never anything to play), so
    /// the empty state shows instead.
    private var hasAnyMatchingExercises: Bool {
        activeModules.contains { module in
            module.exercises.contains { matchesGameSettings($0) }
        }
    }

    // Helper to check if a module has incomplete exercises matching current game settings
    private func hasIncompleteExercises(in module: QuizModule) -> Bool {
        return module.exercises.contains {
            !isExerciseCompleted($0) && matchesGameSettings($0)
        }
    }
    
    // Helper to check if an exercise is completed
    // An exercise is considered complete when it has at least one correct attempt
    private func isExerciseCompleted(_ exercise: QuizExercise) -> Bool {
        return exercise.correctAttempts > 0
    }
    
    // Computed property to get current module
    private var currentModule: QuizModule? {
        let pool = activeModules
        guard currentModuleIndex < pool.count else { return nil }
        return pool[currentModuleIndex]
    }
    
    /// One-time cleanup for stores created before the "Listen & Pick Letter"
    /// mode was removed (build 10): delete its exercises, and delete any
    /// module that contained nothing else (the old "— Easy" letter modules).
    /// The enum case itself survives only so this data decodes at all.
    private func purgeLegacyLetterExercises() {
        let legacy = exercises.filter { $0.questionFormat.exerciseTypeRaw == .audioToLetter }
        guard !legacy.isEmpty else { return }
        // Judge modules before deleting their exercises, while the
        // relationship still holds the full set.
        let emptiedModules = Set(legacy.compactMap { $0.module }).filter { module in
            module.exercises.allSatisfy { $0.questionFormat.exerciseTypeRaw == .audioToLetter }
        }
        for exercise in legacy { modelContext.delete(exercise) }
        for module in emptiedModules { modelContext.delete(module) }
    }

    // Reset progress to start over. In restricted-practice mode, only the
    // exercises in the active set get reset so other modules aren't disturbed.
    private func resetProgress() {
        let toReset: [QuizExercise]
        if let restrictedModule {
            toReset = restrictedModule.exercises
        } else {
            toReset = exercises
        }
        for exercise in toReset {
            exercise.correctAttempts = 0
            exercise.incorrectAttempts = 0
            exercise.lastAttemptAt = nil
            exercise.lastCorrectAt = nil
            exercise.lastHintCount = 0
            exercise.consecutiveCorrect = 0
            exercise.teachingCount = 0
        }
        sessionSignals = SessionSignals()
        currentModuleIndex = 0
        generateNewActivity()
    }
}

// MARK: - Preview
#Preview {
    // Note: This preview might crash if you don't set up the ModelContainer
    // inside the preview, but the UI structure will be visible.
    MainView()
}
