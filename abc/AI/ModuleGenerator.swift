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

    /// One round-trip to the on-device model: pick themed words from the
    /// allowlist. Validation of the response happens in the factory.
    static func generate(theme: String?, vocabulary: [String]) async throws -> GeneratedModule {
        let instructions = """
            You build tiny spelling word sets for a child aged 4 to 6 who is \
            learning to read. You must pick words ONLY from the allowed word \
            list given in the prompt — never invent or modify words. Pick \
            words that fit together under one simple theme a young child \
            understands, and prefer words of similar length so the set feels \
            evenly difficult. If the requested theme has few or no matching \
            words in the list, pick the closest related words available — \
            and the title must honestly describe the words you actually \
            picked, never the requested theme alone.
            """
        let trimmedTheme = theme?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let themeLine = trimmedTheme.isEmpty
            ? "Pick any one simple, fun theme a young child would love."
            : "Theme: \(trimmedTheme)."
        let prompt = """
            \(themeLine)
            Allowed word list: \(vocabulary.joined(separator: ", ")).
            Choose 6 to 10 words from the allowed list that fit the theme, \
            and give the set a short, fun title.
            """
        let session = LanguageModelSession(instructions: instructions)
        return try await session.respond(to: prompt, generating: GeneratedModule.self).content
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
        in context: ModelContext
    ) async throws -> QuizModule {
        let allExercises = modules.flatMap { $0.exercises }
        let existingAnswers = Set(allExercises.compactMap { $0.answer?.lowercased() })
        let lengthBand = GeneratedModuleFactory.generatedLengthBand(for: allExercises)

        let source = GeneratedModuleFactory.vocabularySource(for: languageCode)
        let vocabulary = GeneratedModuleFactory.allowedVocabulary(
            from: source,
            existingAnswers: existingAnswers,
            lengthBand: lengthBand
        )
        guard vocabulary.count >= GeneratedModuleFactory.minWords else {
            throw GeneratedModuleFactory.GenerationFailure.vocabularyTooSmall
        }

        let generated = try await generate(theme: theme, vocabulary: vocabulary)

        let words = GeneratedModuleFactory.validate(
            words: generated.words,
            allowlist: Set(vocabulary),
            existingAnswers: existingAnswers,
            lengthBand: lengthBand
        )
        guard words.count >= GeneratedModuleFactory.minWords else {
            throw GeneratedModuleFactory.GenerationFailure.tooFewValidWords(kept: words.count)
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
