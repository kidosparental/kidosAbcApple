//
//  MainView+Subviews.swift
//  abc
//
//  The game screen's building blocks: HUD, hint row, activity stage,
//  control bar, and the volume warning. State lives in MainView.swift;
//  serving/scoring logic lives in MainView+GameLogic.swift.
//

import SwiftUI
import AVFoundation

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
    var hintAvailable: Bool {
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
