//
//  OnboardingView+ContentGeneration.swift
//  abc
//
//  Default-curriculum creation for onboarding: builds the typing or
//  multiple-choice module sets for the selected language. State lives in
//  OnboardingView.swift.
//

import SwiftUI
import SwiftData

extension OnboardingView {

    func generateCurriculumContent() {
        isGeneratingContent = true
        showCompletionMessage = false

        Task {
            await generateSampleContent()

            await MainActor.run {
                isGeneratingContent = false
                showCompletionMessage = true
            }
        }
    }

    /// Get or create a module with the given title. Calls `result(didCreate:)` once with whether a new module was inserted.
    private func ensureModule(title: String, order: Int, difficulty: PlayDifficulty, result: (Bool) -> Void) -> QuizModule {
        if let existing = quizModules.first(where: { $0.title == title }) {
            // Backfill difficulty for legacy modules that don't have one yet
            if existing.difficulty == nil {
                existing.difficulty = difficulty.rawValue
            }
            result(false)
            return existing
        }
        let module = QuizModule(title: title, order: order, difficulty: difficulty.rawValue)
        modelContext.insert(module)
        result(true)
        return module
    }

    private func generateSampleContent() async {
        await MainActor.run {
            var addedModules = 0
            var addedExercises = 0

            guard let curriculum = typingCurricula[selectedLanguageForGuessing] else {
                return
            }

            // Precompute resources for multiple-choice generation
            let allAssets = Array(Set(curriculum.flatMap { $0.words.map { $0.asset } }))

            // The MC curriculum's spelling modules reuse the configured input
            // type where it's a spelling type; otherwise default to keyboard.
            let spellingType: ExerciseType
            switch questionFormat.exerciseTypeRaw {
            case .keyboard, .dragAndDrop:
                spellingType = questionFormat.exerciseTypeRaw
            default:
                spellingType = .keyboard
            }

            for level in curriculum {
                switch curriculumChoice {
                case .defaultTyping:
                    // Single module per level, tagged as Hard
                    let module = ensureModule(
                        title: level.title,
                        order: level.id - 1,
                        difficulty: .hard
                    ) { didCreate in
                        if didCreate { addedModules += 1 }
                    }

                    for wordItem in level.words {
                        let exerciseExists = module.exercises.contains {
                            $0.answer == wordItem.display
                                && $0.questionFormat.exerciseTypeRaw == questionFormat.exerciseTypeRaw
                        }
                        if exerciseExists { continue }

                        let newExercise = QuizExercise(
                            questionAssetImg: wordItem.asset,
                            hint: wordItem.display.uppercased().map { String($0) }.joined(separator: " "),
                            answer: wordItem.display,
                            languageCode: selectedLanguageForGuessing,
                            questionFomat: questionFormat,
                            module: module
                        )
                        modelContext.insert(newExercise)
                        addedExercises += 1
                    }

                case .defaultMultipleChoice:
                    // Easy module: word text → picture MC
                    let easyModule = ensureModule(
                        title: "\(level.title) — Easy",
                        order: (level.id - 1) * 2,
                        difficulty: .easy
                    ) { if $0 { addedModules += 1 } }

                    for wordItem in level.words {
                        let easyDistractors = allAssets.filter { $0 != wordItem.asset }.shuffled().prefix(3)
                        let easyOptions = (Array(easyDistractors) + [wordItem.asset]).shuffled()
                        let easyExercise = QuizExercise(
                            questionAssetImg: wordItem.asset,
                            hint: nil,
                            answer: wordItem.display,
                            languageCode: selectedLanguageForGuessing,
                            options: easyOptions,
                            questionFomat: QuestionFormat(showPicture: false, showSpeaker: false, exerciseTypeRaw: .wordToPicture),
                            module: easyModule
                        )
                        modelContext.insert(easyExercise)
                        addedExercises += 1
                    }

                    // Hard module: typing/drag spelling
                    let hardModule = ensureModule(
                        title: "\(level.title) — Hard",
                        order: (level.id - 1) * 2 + 1,
                        difficulty: .hard
                    ) { if $0 { addedModules += 1 } }

                    for wordItem in level.words {
                        let hardExercise = QuizExercise(
                            questionAssetImg: wordItem.asset,
                            hint: wordItem.display.uppercased().map { String($0) }.joined(separator: " "),
                            answer: wordItem.display,
                            languageCode: selectedLanguageForGuessing,
                            questionFomat: QuestionFormat(
                                showPicture: true,
                                showSpeaker: true,
                                exerciseTypeRaw: spellingType
                            ),
                            module: hardModule
                        )
                        modelContext.insert(hardExercise)
                        addedExercises += 1
                    }

                case .custom:
                    break
                }
            }

            // Save the context
            do {
                try modelContext.save()

                var messages: [String] = []
                if addedModules > 0 {
                    messages.append("\(addedModules) module(s)")
                }
                if addedExercises > 0 {
                    messages.append("\(addedExercises) exercise(s)")
                }

                if !messages.isEmpty {
                    completionMessage = "Successfully added " + messages.joined(separator: " and ") + "!"
                } else {
                    completionMessage = "Content already exists! \(quizModules.count) modules with \(exercises.count) exercises."
                }

                print(completionMessage)
            } catch {
                completionMessage = "Error saving content: \(error.localizedDescription)"
                print(completionMessage)
            }
        }
    }
}
