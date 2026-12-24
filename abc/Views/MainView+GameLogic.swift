//
//  MainView+GameLogic.swift
//  abc
//
//  The game loop: exercise serving (fixed difficulties + the adaptive Auto
//  mode), completion handling and scoring, lesson follow-up, and progress
//  reset. State lives in MainView.swift; subviews in MainView+Subviews.swift.
//

import SwiftUI
import SwiftData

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
    func handleLessonFinished() {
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

    /// The app went to the background. Solved words don't need replacing, and
    /// a mini-lesson shows the spelling anyway, so neither counts.
    func noteAppLeft() {
        guard currentExercise != nil, !showSuccess, lessonExercise == nil else { return }
        needsWordReplacement = true
    }

    /// Swap out a word the child left the app on. Waits while a sheet or
    /// settings covers the game, because a fresh typing view speaks its word
    /// and raises the keyboard; closing the cover calls this again. Leaving
    /// isn't recorded as an attempt, so it never hurts the child's stats.
    func replaceWordIfNeeded() {
        // Don't check `scenePhase` here: sheet `onDismiss` closures can hold a
        // stale copy of it, which silently skips the swap.
        guard needsWordReplacement, !showRewardSheet, !isParentAreaOpen else { return }
        generateNewActivity(avoiding: currentExercise?.answer)
    }

    /// - Parameter avoidedAnswer: a word not to serve again unless it's the
    ///   only one left. Auto mode already avoids recently served words.
    func generateNewActivity(avoiding avoidedAnswer: String? = nil) {
        needsWordReplacement = false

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
        // the active settings, preferring one with a word other than the
        // avoided one.
        let candidates = pool.map { module in
            module.exercises.filter { !isExerciseCompleted($0) && matchesGameSettings($0) }
        }
        func isAllowed(_ exercise: QuizExercise) -> Bool {
            guard let avoidedAnswer else { return true }
            return exercise.answer?.lowercased() != avoidedAnswer.lowercased()
        }
        guard let moduleIndex = candidates.firstIndex(where: { $0.contains(where: isAllowed) })
                ?? candidates.firstIndex(where: { !$0.isEmpty }) else {
            currentModuleIndex = pool.count
            currentExercise = nil
            scoreForActivity = nil
            return
        }
        currentModuleIndex = moduleIndex

        let allowed = candidates[moduleIndex].filter(isAllowed)
        if let exercise = (allowed.isEmpty ? candidates[moduleIndex] : allowed).randomElement() {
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
    var hasAnyMatchingExercises: Bool {
        activeModules.contains { module in
            module.exercises.contains { matchesGameSettings($0) }
        }
    }

    // Helper to check if an exercise is completed
    // An exercise is considered complete when it has at least one correct attempt
    func isExerciseCompleted(_ exercise: QuizExercise) -> Bool {
        return exercise.correctAttempts > 0
    }

    // Computed property to get current module
    var currentModule: QuizModule? {
        let pool = activeModules
        guard currentModuleIndex < pool.count else { return nil }
        return pool[currentModuleIndex]
    }

    /// One-time cleanup for stores created before the "Listen & Pick Letter"
    /// mode was removed (build 10): delete its exercises, and delete any
    /// module that contained nothing else (the old "— Easy" letter modules).
    /// The enum case itself survives only so this data decodes at all.
    func purgeLegacyLetterExercises() {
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
    func resetProgress() {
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
