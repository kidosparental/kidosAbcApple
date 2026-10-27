//
//  LessonScriptTests.swift
//  abcTests
//
//  The mini-lesson's deterministic half: the fallback template every device
//  plays, and the validator that gates anything the on-device model writes.
//  The player and TTS are device-verified; everything structural is pinned
//  down here.
//

import Foundation
import Testing
@testable import abc

@Suite("LessonScript")
struct LessonScriptTests {

    @Test func fallbackPromptsEveryLetterInOrderAndCelebrates() {
        let steps = LessonScript.fallbackScript(for: "cat", hasPicture: true)

        #expect(steps.first == .showPicture)
        #expect(steps.last == .celebrate)

        let prompts = steps.compactMap { step -> Int? in
            if case .tapLetterPrompt(let index) = step { return index }
            return nil
        }
        #expect(prompts == [0, 1, 2])

        // The template must pass its own validator — if these drift apart,
        // the fallback itself would get rejected at play time.
        #expect(LessonScript.validate(steps, for: "cat"))
    }

    @Test func fallbackWithoutPictureSkipsShowPicture() {
        let steps = LessonScript.fallbackScript(for: "dog", hasPicture: false)
        #expect(!steps.contains(.showPicture))
        #expect(LessonScript.validate(steps, for: "dog"))
    }

    @Test func validatorRejectsOutOfBoundsLetterIndex() {
        var steps = LessonScript.fallbackScript(for: "cat", hasPicture: false)
        steps.insert(.highlightLetter(3), at: 0)   // "cat" has indices 0...2
        #expect(!LessonScript.validate(steps, for: "cat"))
    }

    @Test func validatorRejectsMissingOrOutOfOrderPrompts() {
        // Missing a letter: only 2 of 3 prompts.
        let missing: [LessonStep] = [
            .speak("cat"),
            .tapLetterPrompt(0), .tapLetterPrompt(1),
            .celebrate
        ]
        #expect(!LessonScript.validate(missing, for: "cat"))

        // All letters present but shuffled.
        let shuffled: [LessonStep] = [
            .tapLetterPrompt(0), .tapLetterPrompt(2), .tapLetterPrompt(1),
            .celebrate
        ]
        #expect(!LessonScript.validate(shuffled, for: "cat"))
    }

    @Test func validatorRejectsOverlongSpeechAndPauses() {
        let longLine = String(repeating: "a", count: LessonScript.maxSpeakLength + 1)
        var steps = LessonScript.fallbackScript(for: "cat", hasPicture: false)
        steps.insert(.speak(longLine), at: 0)
        #expect(!LessonScript.validate(steps, for: "cat"))

        var paused = LessonScript.fallbackScript(for: "cat", hasPicture: false)
        paused.insert(.pause(10), at: 0)
        #expect(!LessonScript.validate(paused, for: "cat"))
    }

    @Test func validatorRejectsMissingTrailingCelebrate() {
        var steps = LessonScript.fallbackScript(for: "cat", hasPicture: false)
        steps.removeLast()
        #expect(!LessonScript.validate(steps, for: "cat"))
    }

    @Test func validatorRejectsEmptyInputs() {
        #expect(!LessonScript.validate([], for: "cat"))
        #expect(!LessonScript.validate([.celebrate], for: ""))
    }
}
