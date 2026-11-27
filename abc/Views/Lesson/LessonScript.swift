//
//  LessonScript.swift
//  abc
//
//  The mini-lesson's step model: a short guided moment for a stuck word —
//  see the picture, hear the word, tap each glowing letter, celebrate.
//  `fallbackScript` is the deterministic template that ships value to every
//  device; AI personalization (LessonGenerator) may wrap it, but anything a
//  model produces must pass `validate` or the fallback plays instead. The
//  model may degrade; the kid experience may not.
//

import Foundation

enum LessonStep: Equatable {
    case speak(String)
    case speakLetter(Character)
    case showPicture
    case highlightLetter(Int)
    case tapLetterPrompt(Int)
    case speakWordSlowly
    case celebrate
    case pause(TimeInterval)
}

enum LessonScript {

    /// Spoken lines are kept short — a 4-6 year old loses the thread fast.
    static let maxSpeakLength = 60
    static let maxPause: TimeInterval = 3

    /// The tap-along core every lesson shares: highlight a letter, speak it,
    /// wait for the child to tap it — in order, one letter at a time.
    static func coreSteps(for word: String) -> [LessonStep] {
        var steps: [LessonStep] = []
        for (index, letter) in word.enumerated() {
            steps.append(.highlightLetter(index))
            steps.append(.speakLetter(letter))
            steps.append(.tapLetterPrompt(index))
        }
        return steps
    }

    /// The deterministic lesson: picture → word → tap-along letters → the
    /// word again, slowly → celebrate. Language-neutral (every spoken piece
    /// derives from the word itself), so it works for any curriculum locale.
    static func fallbackScript(for word: String, hasPicture: Bool) -> [LessonStep] {
        var steps: [LessonStep] = []
        if hasPicture {
            steps.append(.showPicture)
            steps.append(.pause(0.5))
        }
        steps.append(.speak(word))
        steps.append(.pause(0.4))
        steps.append(contentsOf: coreSteps(for: word))
        steps.append(.pause(0.3))
        steps.append(.speakWordSlowly)
        steps.append(.celebrate)
        return steps
    }

    /// True when a script can't confuse or dead-end the child: indices in
    /// bounds, every letter prompted exactly once in order (the tap-along is
    /// what the player's UI advances on), spoken lines short, pauses sane,
    /// and it ends on the celebration.
    static func validate(_ steps: [LessonStep], for word: String) -> Bool {
        guard !word.isEmpty, !steps.isEmpty else { return false }
        guard steps.count <= 3 * word.count + 10 else { return false }
        guard steps.last == .celebrate else { return false }

        var promptedIndices: [Int] = []
        for step in steps {
            switch step {
            case .speak(let text):
                guard !text.isEmpty, text.count <= maxSpeakLength else { return false }
            case .highlightLetter(let index):
                guard (0..<word.count).contains(index) else { return false }
            case .tapLetterPrompt(let index):
                guard (0..<word.count).contains(index) else { return false }
                promptedIndices.append(index)
            case .pause(let seconds):
                guard seconds >= 0, seconds <= maxPause else { return false }
            case .speakLetter, .showPicture, .speakWordSlowly, .celebrate:
                break
            }
        }
        return promptedIndices == Array(0..<word.count)
    }
}
