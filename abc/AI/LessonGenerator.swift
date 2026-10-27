//
//  LessonGenerator.swift
//  abc
//
//  On-device personalization for mini-lessons: the model writes only the
//  warm intro line and the closing cheer — the structural letter steps stay
//  deterministic (LessonScript.coreSteps), so there are no indices for a
//  small model to get wrong. Everything is validated and raced against a
//  short deadline; any miss falls back to the template script.
//

import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
enum LessonGenerator {

    /// A frustrated kid is waiting behind this call — past the deadline the
    /// deterministic fallback plays instead.
    static let deadline: TimeInterval = 2.0

    @Generable
    struct LessonLines {
        @Guide(description: "A short, warm opening line for a child aged 4 to 6 who is about to learn to spell the given word. Mention the word. At most 8 words, no emoji.")
        var intro: String
        @Guide(description: "A short, excited cheer for the child who just spelled the word. At most 6 words, no emoji.")
        var cheer: String
    }

    /// A personalized lesson script, or nil when the model is unavailable,
    /// too slow, or produced something that fails validation. English only —
    /// the fallback script is language-neutral, these lines are not.
    static func script(
        for word: String,
        languageCode: String?,
        hasPicture: Bool
    ) async -> [LessonStep]? {
        guard (languageCode ?? "en-US").hasPrefix("en") else { return nil }
        guard case .available = SystemLanguageModel.default.availability else { return nil }

        return await withTaskGroup(of: [LessonStep]?.self) { group in
            group.addTask {
                await generate(word: word, hasPicture: hasPicture)
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(deadline * 1_000_000_000))
                return nil
            }
            // Whichever finishes first wins — generation, or the deadline.
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    private static func generate(word: String, hasPicture: Bool) async -> [LessonStep]? {
        let instructions = """
            You write two tiny spoken lines for a children's spelling lesson. \
            The listener is 4 to 6 years old and cannot read. Keep every line \
            short, warm, and simple.
            """
        let prompt = """
            The word being learned is "\(word.lowercased())". Write the \
            opening line and the cheer.
            """
        let session = LanguageModelSession(instructions: instructions)
        guard let lines = try? await session.respond(to: prompt, generating: LessonLines.self).content else {
            return nil
        }

        var steps: [LessonStep] = []
        if hasPicture {
            steps.append(.showPicture)
            steps.append(.pause(0.5))
        }
        steps.append(.speak(lines.intro))
        steps.append(.pause(0.4))
        steps.append(.speak(word))
        steps.append(.pause(0.4))
        steps.append(contentsOf: LessonScript.coreSteps(for: word))
        steps.append(.pause(0.3))
        steps.append(.speakWordSlowly)
        steps.append(.speak(lines.cheer))
        steps.append(.celebrate)

        return LessonScript.validate(steps, for: word) ? steps : nil
    }
}
#endif
