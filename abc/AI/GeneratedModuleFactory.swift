//
//  GeneratedModuleFactory.swift
//  abc
//
//  Deterministic half of AI word-set generation: builds the vocabulary the
//  model may pick from, validates what came back, and turns the surviving
//  words into a QuizModule. No FoundationModels dependency — everything here
//  is plain Swift so it runs (and unit-tests) on every device.
//

import Foundation
import SwiftData

enum GeneratedModuleFactory {

    /// Hard caps on a generated set. Below `minWords` the whole set is
    /// rejected — a 2-word module isn't worth the kid's attention.
    static let minWords = 4
    static let maxWords = 8
    /// The prompt lists at most this many candidate words (context budget).
    static let vocabularyCap = 80
    /// Generated words may be this many letters past the child's longest
    /// cleanly-spelled word, mirroring the engine's length ladder.
    static let lengthHeadroom = 2
    static let minWordLength = 2

    enum GenerationFailure: LocalizedError {
        case vocabularyTooSmall
        case tooFewValidWords(kept: Int)

        var errorDescription: String? {
            switch self {
            case .vocabularyTooSmall:
                return "There aren't enough new words at your child's level to make a set right now."
            case .tooFewValidWords(let kept):
                return "The word set couldn't be made — only \(kept) usable word(s) came back. Please try again."
            }
        }
    }

    // MARK: - Vocabulary

    /// Every word we're willing to offer the model, mapped to its picture:
    /// an asset-catalog name, or an "emoji:🦊" sentinel. English gets the
    /// full asset catalog plus the emoji vocabulary; other languages get
    /// their curriculum words (whose assets are shared English names).
    static func vocabularySource(for languageCode: String) -> [String: String] {
        var source: [String: String] = [:]

        if let curriculum = typingCurricula[languageCode] {
            for level in curriculum {
                for item in level.words {
                    source[item.display.lowercased()] = item.asset
                }
            }
        }

        if languageCode.hasPrefix("en") {
            // Asset names double as English words.
            for asset in CustomExerciseBuilder.allBundledAssets {
                source[asset.lowercased()] = asset
            }
            // Emoji only widen coverage — a real picture wins when both exist.
            for (word, _) in EmojiVocabulary.pairs where source[word] == nil {
                source[word] = EmojiVocabulary.picture(for: word)
            }
        }

        return source
    }

    /// The slice of the vocabulary the prompt actually lists: in the child's
    /// length band, not already in the curriculum, capped and shuffled so
    /// repeated generations see different candidates.
    static func allowedVocabulary(
        from source: [String: String],
        existingAnswers: Set<String>,
        maxLength: Int
    ) -> [String] {
        let eligible = source.keys.filter { word in
            word.count >= minWordLength
                && word.count <= maxLength
                && !existingAnswers.contains(word)
                && word.allSatisfy { $0.isLetter }
        }
        return Array(eligible.shuffled().prefix(vocabularyCap))
    }

    // MARK: - Validation

    /// Deterministic cleanup of whatever the model produced. Order-preserving:
    /// lowercase + trim, letters only, length in band, in the allowlist,
    /// not already in the curriculum, no duplicates, capped at `maxWords`.
    static func validate(
        words: [String],
        allowlist: Set<String>,
        existingAnswers: Set<String>,
        maxLength: Int
    ) -> [String] {
        var seen = Set<String>()
        var accepted: [String] = []
        for raw in words {
            let word = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard word.count >= minWordLength, word.count <= maxLength else { continue }
            guard word.allSatisfy({ $0.isLetter }) else { continue }
            guard allowlist.contains(word) else { continue }
            guard !existingAnswers.contains(word) else { continue }
            guard seen.insert(word).inserted else { continue }
            accepted.append(word)
            if accepted.count == maxWords { break }
        }
        return accepted
    }

    /// A module title that doesn't collide with an existing one.
    static func uniqueTitle(_ proposed: String, existing: Set<String>) -> String {
        let base = proposed.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = base.isEmpty ? "New Words" : base
        guard existing.contains(title) else { return title }
        var n = 2
        while existing.contains("\(title) \(n)") { n += 1 }
        return "\(title) \(n)"
    }

    // MARK: - Module building

    /// Builds and inserts the QuizModule with a wordToPicture + keyboard
    /// exercise pair per word (the pair is what lets the Phase A ladder work:
    /// the spelling exercise unlocks after the picture one is answered).
    @MainActor
    @discardableResult
    static func makeModule(
        title: String,
        words: [String],
        pictures: [String: String],
        languageCode: String,
        approved: Bool,
        order: Int,
        in context: ModelContext
    ) -> QuizModule {
        let module = QuizModule(title: title, order: order, isCustom: true)
        module.generatedByAI = true
        module.isApproved = approved
        module.createdAt = Date()
        context.insert(module)

        for word in words {
            let picture = pictures[word]

            if let picture {
                let exercise = QuizExercise(
                    questionAssetImg: picture,
                    hint: nil,
                    answer: word,
                    languageCode: languageCode,
                    options: pictureOptions(for: picture, among: words.compactMap { pictures[$0] }),
                    questionFomat: CustomExerciseBuilder.questionFormat(for: .wordToPicture),
                    module: module
                )
                context.insert(exercise)
                module.exercises.append(exercise)
            }

            let spelling = QuizExercise(
                questionAssetImg: picture,
                hint: CustomExerciseBuilder.derivedHint(for: .keyboard, answer: word),
                answer: word,
                languageCode: languageCode,
                questionFomat: QuestionFormat(
                    showPicture: picture != nil,
                    showSpeaker: true,
                    exerciseTypeRaw: .keyboard
                ),
                module: module
            )
            context.insert(spelling)
            module.exercises.append(spelling)
        }

        return module
    }

    /// Four picture choices: the answer plus three distractors, preferring
    /// the set's own pictures and topping up from the bundled assets.
    static func pictureOptions(for answerPicture: String, among setPictures: [String]) -> [String] {
        var distractors = Array(Set(setPictures.filter { $0 != answerPicture })).shuffled()
        if distractors.count < 3 {
            let fill = CustomExerciseBuilder.allBundledAssets
                .filter { $0 != answerPicture && !distractors.contains($0) }
                .shuffled()
            distractors.append(contentsOf: fill)
        }
        return (Array(distractors.prefix(3)) + [answerPicture]).shuffled()
    }

    // MARK: - Mastery band

    /// The longest word length a generated set may contain, derived from the
    /// same "longest cleanly-spelled word" signal the engine uses.
    static func maxGeneratedLength(for exercises: [QuizExercise]) -> Int {
        let cleanHardLengths = exercises
            .filter { e in
                let type = e.questionFormat.exerciseTypeRaw
                return (type == .keyboard || type == .dragAndDrop)
                    && e.correctAttempts > 0 && e.lastHintCount <= 1
            }
            .compactMap { $0.answer?.count }
        let comfortable = cleanHardLengths.max() ?? AdaptiveEngine.defaultComfortableLength
        return comfortable + lengthHeadroom
    }
}
