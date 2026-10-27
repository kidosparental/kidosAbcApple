//
//  ModuleGenerator.swift
//  abc
//
//  On-device word-set generation via FoundationModels. The model only picks
//  words from a vetted allowlist handed to it in the prompt — it can theme
//  and title a set, but it cannot introduce vocabulary we can't picture,
//  speak, or trust. Everything deterministic lives in GeneratedModuleFactory.
//

import Foundation
import SwiftData

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
enum ModuleGenerator {

    /// Apple Intelligence availability — can change at runtime (e.g. model
    /// still downloading), so call sites re-check when they appear.
    static var availability: SystemLanguageModel.Availability {
        SystemLanguageModel.default.availability
    }

    static var isAvailable: Bool {
        if case .available = availability { return true }
        return false
    }

    @Generable
    struct GeneratedModule {
        @Guide(description: "A short, fun word-set title for a young child, two or three words, no emoji")
        var title: String
        @Guide(description: "Words picked ONLY from the allowed word list in the prompt, exactly as written there", .count(6...10))
        var words: [String]
    }

    /// For themed requests the model *filters* the allowlist instead of
    /// composing a set — a fixed 6–10 count would force it to pad sparse
    /// themes with off-theme words ("science" sets containing "cup").
    @Generable
    struct ThemeMatches {
        @Guide(description: "A short, fun title for a young child that describes the matching words, two or three words, no emoji")
        var title: String
        // The maximumCount cap is load-bearing: an unbounded array invites a
        // repetition loop where the model emits list items until it exhausts
        // its context window — minutes of generation instead of seconds.
        @Guide(description: "The words from the allowed list that belong to the theme, exactly as written in the list. Empty if none fit.", .maximumCount(25))
        var words: [String]
    }

    /// One round-trip to the on-device model. Validation of the response
    /// happens in the factory.
    static func generate(theme: String?, vocabulary: [String]) async throws -> (title: String, words: [String]) {
        // Normalize so "Science" and "science " behave identically.
        let trimmedTheme = theme?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? ""
        let wordListLine = "Allowed word list: \(vocabulary.joined(separator: ", "))."

        if trimmedTheme.isEmpty {
            // Freeform: the model invents a theme; random sampling keeps
            // repeated generations varied.
            let instructions = """
                You build tiny spelling word sets for a child aged 4 to 6 who \
                is learning to read. You must pick words ONLY from the allowed \
                word list given in the prompt — never invent or modify words. \
                Pick words that fit together under one simple theme a young \
                child understands, and prefer words of similar length so the \
                set feels evenly difficult.
                """
            let prompt = """
                Pick any one simple, fun theme a young child would love.
                \(wordListLine)
                Choose 6 to 10 words from the allowed list that fit the theme, \
                and give the set a short, fun title.
                """
            let session = LanguageModelSession(instructions: instructions)
            let module = try await session.respond(to: prompt, generating: GeneratedModule.self).content
            return (module.title, module.words)
        }

        // Themed: a filtering task — the model selects matching words rather
        // than composing a set, so sparse themes never get padded. Default
        // sampling: greedy decoding tends toward repetition loops on list
        // output.
        let instructions = """
            You sort vocabulary words for a children's spelling app. From the \
            allowed word list in the prompt, select the words that belong \
            to or strongly relate to the given theme. Never invent words, \
            never change how a word is written, and never include a word that \
            does not fit the theme. If only a few words fit, return only those.
            """
        let prompt = """
            Theme: \(trimmedTheme).
            \(wordListLine)
            List the words from the allowed list that fit this theme (up to \
            25), and give the set a short, fun title that describes those \
            words.
            """
        let session = LanguageModelSession(instructions: instructions)
        let matches = try await session.respond(to: prompt, generating: ThemeMatches.self).content
        return (matches.title, matches.words)
    }

    /// Full pipeline: build the allowlist from the child's current level,
    /// ask the model, validate, and insert the module (pending review when
    /// `approved` is false). Returns the new module.
    @MainActor
    @discardableResult
    static func generateWordSet(
        theme: String?,
        modules: [QuizModule],
        languageCode: String,
        approved: Bool,
        highWaterMark: Int = 0,
        in context: ModelContext
    ) async throws -> QuizModule {
        let allExercises = modules.flatMap { $0.exercises }
        let existingAnswers = Set(allExercises.compactMap { $0.answer?.lowercased() })
        let lengthBand = GeneratedModuleFactory.generatedLengthBand(
            for: allExercises,
            highWaterMark: highWaterMark
        )

        let source = GeneratedModuleFactory.vocabularySource(for: languageCode)
        let vocabulary = GeneratedModuleFactory.allowedVocabulary(
            from: source,
            existingAnswers: existingAnswers,
            lengthBand: lengthBand
        )
        guard vocabulary.count >= GeneratedModuleFactory.minWords else {
            throw GeneratedModuleFactory.GenerationFailure.vocabularyTooSmall
        }

        let isThemed = !(theme?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        let generated = try await generate(theme: theme, vocabulary: vocabulary)

        let words = GeneratedModuleFactory.validate(
            words: generated.words,
            allowlist: Set(vocabulary),
            existingAnswers: existingAnswers,
            lengthBand: lengthBand
        )
        guard words.count >= GeneratedModuleFactory.minWords else {
            throw isThemed
                ? GeneratedModuleFactory.GenerationFailure.themeTooNarrow(matched: words.count)
                : GeneratedModuleFactory.GenerationFailure.tooFewValidWords(kept: words.count)
        }

        let title = GeneratedModuleFactory.uniqueTitle(
            generated.title,
            existing: Set(modules.map { $0.title })
        )
        let order = (modules.map { $0.order }.max() ?? -1) + 1

        let module = GeneratedModuleFactory.makeModule(
            title: title,
            words: words,
            pictures: source,
            languageCode: languageCode,
            approved: approved,
            order: order,
            in: context
        )
        try context.save()
        return module
    }
}
#endif
