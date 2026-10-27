//
//  GeneratedModuleFactoryTests.swift
//  abcTests
//
//  The deterministic half of AI word-set generation: allowlist building,
//  validation of model output, and module construction. The model itself is
//  never called here — these tests pin down everything around it.
//

import Foundation
import SwiftData
import Testing
@testable import abc

@Suite("GeneratedModuleFactory validation")
struct GeneratedModuleFactoryValidationTests {

    private let allowlist: Set<String> = [
        "cat", "fox", "sun", "moon", "star", "taco", "robot", "balloon",
        "dog", "pig", "bee", "owl"
    ]

    @Test func acceptsOnlyAllowlistedWords() {
        let words = GeneratedModuleFactory.validate(
            words: ["cat", "dragon", "fox"],
            allowlist: allowlist,
            existingAnswers: [],
            lengthBand: 2...10
        )
        #expect(words == ["cat", "fox"])
    }

    @Test func normalizesCaseAndWhitespace() {
        let words = GeneratedModuleFactory.validate(
            words: [" Cat ", "FOX"],
            allowlist: allowlist,
            existingAnswers: [],
            lengthBand: 2...10
        )
        #expect(words == ["cat", "fox"])
    }

    @Test func rejectsNonLetterCharacters() {
        let words = GeneratedModuleFactory.validate(
            words: ["ice-cream", "two words", "cat!", "sun"],
            allowlist: allowlist.union(["ice-cream", "two words", "cat!"]),
            existingAnswers: [],
            lengthBand: 2...20
        )
        #expect(words == ["sun"])
    }

    @Test func rejectsWordsOutsideLengthBandAtBothEnds() {
        let words = GeneratedModuleFactory.validate(
            words: ["balloon", "cat", "moon"],
            allowlist: allowlist,
            existingAnswers: [],
            lengthBand: 4...5
        )
        // "balloon" (7) is past the band, "cat" (3) is below it.
        #expect(words == ["moon"])
    }

    @Test func rejectsWordsAlreadyInCurriculum() {
        let words = GeneratedModuleFactory.validate(
            words: ["cat", "fox"],
            allowlist: allowlist,
            existingAnswers: ["cat"],
            lengthBand: 2...10
        )
        #expect(words == ["fox"])
    }

    @Test func dedupesAndCapsAtMaxWords() {
        let many = [
            "cat", "cat", "fox", "sun", "moon", "star", "taco",
            "robot", "balloon", "sun", "dog", "pig", "bee", "owl"
        ]
        let words = GeneratedModuleFactory.validate(
            words: many,
            allowlist: allowlist,
            existingAnswers: [],
            lengthBand: 2...10
        )
        #expect(GeneratedModuleFactory.maxWords == 10)
        #expect(words.count == GeneratedModuleFactory.maxWords)
        #expect(Set(words).count == words.count)
    }

    @Test func uniqueTitleAvoidsCollisionsAndEmptyTitles() {
        #expect(GeneratedModuleFactory.uniqueTitle("Ocean Pals", existing: []) == "Ocean Pals")
        #expect(GeneratedModuleFactory.uniqueTitle("Ocean Pals", existing: ["Ocean Pals"]) == "Ocean Pals 2")
        #expect(GeneratedModuleFactory.uniqueTitle("Ocean Pals", existing: ["Ocean Pals", "Ocean Pals 2"]) == "Ocean Pals 3")
        #expect(GeneratedModuleFactory.uniqueTitle("   ", existing: []) == "New Words")
    }
}

@Suite("GeneratedModuleFactory vocabulary")
struct GeneratedModuleFactoryVocabularyTests {

    @Test func englishSourceCoversAssetsAndEmoji() {
        let source = GeneratedModuleFactory.vocabularySource(for: "en-US")
        // Bundled-asset words map to the asset itself…
        #expect(source["cat"] == "cat")
        // …emoji-only words get the sentinel…
        #expect(source["robot"] == "emoji:🤖")
        // …a word whose "asset" has no real image falls back to its emoji
        // (the Latvian curriculum references fox/wolf assets that were never
        // added to the catalog)…
        #expect(source["fox"] == "emoji:🦊")
        #expect(source["wolf"] == "emoji:🐺")
        // …and a word with neither a real image nor an emoji is dropped.
        #expect(source["forest"] == nil)
    }

    @Test func allowedVocabularyRespectsBandAndExclusions() {
        let source = ["cat": "cat", "balloon": "emoji:🎈", "sun": "sun", "fox": "fox"]
        let vocabulary = GeneratedModuleFactory.allowedVocabulary(
            from: source,
            existingAnswers: ["cat"],
            lengthBand: 3...4
        )
        #expect(!vocabulary.contains("cat"))      // already in curriculum
        #expect(!vocabulary.contains("balloon"))  // longer than the band
        #expect(Set(vocabulary).isSubset(of: ["sun", "fox"]))
        #expect(vocabulary.count == 2)
    }

    @Test func pictureOptionsContainAnswerAndFourDistinctChoices() {
        let options = GeneratedModuleFactory.pictureOptions(
            for: "emoji:🦊",
            among: ["emoji:🦊", "cat", "sun"]
        )
        #expect(options.count == 4)
        #expect(options.contains("emoji:🦊"))
        #expect(Set(options).count == 4)
    }

    @Test func generatedLengthBandFallsBackToDefault() {
        let comfortable = AdaptiveEngine.defaultComfortableLength
        let expected = comfortable...(comfortable + GeneratedModuleFactory.lengthHeadroom)
        #expect(GeneratedModuleFactory.generatedLengthBand(for: []) == expected)
    }

    @Test func generatedLengthBandHonorsHighWaterMark() {
        // With no exercise stats the mark floors the band…
        let marked = GeneratedModuleFactory.generatedLengthBand(for: [], highWaterMark: 6)
        let expectedMarked = 6...(6 + GeneratedModuleFactory.lengthHeadroom)
        #expect(marked == expectedMarked)
        // …and an unset mark (0) changes nothing.
        let comfortable = AdaptiveEngine.defaultComfortableLength
        let expectedDefault = comfortable...(comfortable + GeneratedModuleFactory.lengthHeadroom)
        #expect(GeneratedModuleFactory.generatedLengthBand(for: [], highWaterMark: 0) == expectedDefault)
    }
}

@Suite("GeneratedModuleFactory module building")
@MainActor
struct GeneratedModuleFactoryBuildTests {

    private func makeInMemoryContext() throws -> ModelContext {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: QuizModule.self, QuizExercise.self,
            configurations: config
        )
        return ModelContext(container)
    }

    @Test func buildsSiblingPairPerWordWithApprovalState() throws {
        let context = try makeInMemoryContext()
        let module = GeneratedModuleFactory.makeModule(
            title: "Night Sky",
            words: ["moon", "star"],
            pictures: ["moon": "moon", "star": "emoji:⭐"],
            languageCode: "en-US",
            approved: false,
            order: 7,
            in: context
        )

        #expect(module.generatedByAI)
        #expect(!module.isApproved)
        #expect(module.isCustom)
        #expect(module.order == 7)
        #expect(module.createdAt != nil)

        // One wordToPicture + one keyboard exercise per word.
        #expect(module.exercises.count == 4)
        let byType = Dictionary(grouping: module.exercises) { $0.questionFormat.exerciseTypeRaw }
        #expect(byType[.wordToPicture]?.count == 2)
        #expect(byType[.keyboard]?.count == 2)

        // The picture exercise carries 4 options including the answer picture.
        let moonPicture = try #require(
            byType[.wordToPicture]?.first { $0.answer == "moon" }
        )
        #expect(moonPicture.options?.count == 4)
        #expect(moonPicture.options?.contains("moon") == true)

        // The spelling exercise gets the spaced hint and the shared picture.
        let starSpelling = try #require(
            byType[.keyboard]?.first { $0.answer == "star" }
        )
        #expect(starSpelling.hint == "S T A R")
        #expect(starSpelling.questionAssetImg == "emoji:⭐")
        #expect(starSpelling.languageCode == "en-US")
    }

    @Test func wordWithoutPictureGetsSpellingExerciseOnly() throws {
        let context = try makeInMemoryContext()
        let module = GeneratedModuleFactory.makeModule(
            title: "No Pictures",
            words: ["zib"],
            pictures: [:],
            languageCode: "en-US",
            approved: true,
            order: 0,
            in: context
        )

        #expect(module.isApproved)
        #expect(module.exercises.count == 1)
        let spelling = try #require(module.exercises.first)
        #expect(spelling.questionFormat.exerciseTypeRaw == .keyboard)
        #expect(spelling.questionFormat.showPicture == false)
    }
}
