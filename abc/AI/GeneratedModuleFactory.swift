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
#if canImport(UIKit)
import UIKit
#endif

enum GeneratedModuleFactory {

    /// Hard caps on a generated set. Below `minWords` the whole set is
    /// rejected — a 2-word module isn't worth the kid's attention.
    static let minWords = 4
    static let maxWords = 10
    /// The prompt lists at most this many candidate words. Short words are
    /// cheap tokens, so a generous cap fits easily in the on-device model's
    /// context — and a bigger slice means a requested theme is far more
    /// likely to have matching words in view.
    static let vocabularyCap = 200
    /// Generated words may be this many letters past the child's longest
    /// cleanly-spelled word, mirroring the engine's length ladder.
    static let lengthHeadroom = 2
    static let minWordLength = 2

    enum GenerationFailure: LocalizedError {
        case vocabularyTooSmall
        case tooFewValidWords(kept: Int)
        case themeTooNarrow(matched: Int)

        var errorDescription: String? {
            switch self {
            case .vocabularyTooSmall:
                return "There aren't enough new words at your child's level to make a set right now."
            case .tooFewValidWords(let kept):
                return "The word set couldn't be made — only \(kept) usable word(s) came back. Please try again."
            case .themeTooNarrow(let matched):
                return "Only \(matched) new word(s) at your child's level fit that theme. Try a broader theme — like animals, food, or colors — or leave the theme empty."
            }
        }
    }

    // MARK: - Vocabulary

    /// True when the name is a real image in the app bundle. The curriculum
    /// word lists reference some asset names that were never added to the
    /// catalog (mostly from the Latvian list), so membership in
    /// `allBundledAssets` is not proof a picture exists.
    static func assetExists(_ name: String) -> Bool {
#if canImport(UIKit)
        return UIImage(named: name) != nil
#else
        return false
#endif
    }

    /// The bundled-asset names that actually resolve to an image.
    static let existingBundledAssets: [String] =
        CustomExerciseBuilder.allBundledAssets.filter { assetExists($0) }

    /// Every word we're willing to offer the model, mapped to its picture:
    /// an asset-catalog name, or an "emoji:🦊" sentinel. English gets the
    /// full asset catalog plus the emoji vocabulary; other languages get
    /// their curriculum words (whose assets are shared English names).
    /// Words with no real picture at all are dropped — a pre-reader can't
    /// use a word they can't see.
    static func vocabularySource(for languageCode: String) -> [String: String] {
        var source: [String: String] = [:]

        if let curriculum = typingCurricula[languageCode] {
            for level in curriculum {
                for item in level.words where assetExists(item.asset) {
                    source[item.display.lowercased()] = item.asset
                }
            }
        }

        if languageCode.hasPrefix("en") {
            // Asset names double as English words.
            for asset in existingBundledAssets {
                source[asset.lowercased()] = asset
            }
            // Emoji widen coverage — a real picture wins when both exist.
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
        lengthBand: ClosedRange<Int>
    ) -> [String] {
        let eligible = source.keys.filter { word in
            lengthBand.contains(word.count)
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
        lengthBand: ClosedRange<Int>
    ) -> [String] {
        var seen = Set<String>()
        var accepted: [String] = []
        for raw in words {
            let word = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard lengthBand.contains(word.count) else { continue }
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
            let fill = existingBundledAssets
                .filter { $0 != answerPicture && !distractors.contains($0) }
                .shuffled()
            distractors.append(contentsOf: fill)
        }
        return (Array(distractors.prefix(3)) + [answerPicture]).shuffled()
    }

    // MARK: - Mastery band

    /// The word-length band a generated set may contain, anchored at the
    /// child's longest cleanly-spelled word (the engine's signal). A tight
    /// band keeps one set evenly difficult — no "cap" sitting next to
    /// "island". `highWaterMark` is the ratcheting child-level stat that
    /// survives stat resets; the band never drops below it.
    static func generatedLengthBand(
        for exercises: [QuizExercise],
        highWaterMark: Int = 0
    ) -> ClosedRange<Int> {
        let cleanHardLengths = exercises
            .filter { e in
                let type = e.questionFormat.exerciseTypeRaw
                return (type == .keyboard || type == .dragAndDrop)
                    && e.correctAttempts > 0 && e.lastHintCount <= 1
            }
            .compactMap { $0.answer?.count }
        let comfortable = max(
            cleanHardLengths.max() ?? AdaptiveEngine.defaultComfortableLength,
            highWaterMark
        )
        return max(minWordLength, comfortable)...(comfortable + lengthHeadroom)
    }
}
