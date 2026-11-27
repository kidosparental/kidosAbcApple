//
//  QuizExercise.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import Foundation
import SwiftData

enum PlayDifficulty: String, CaseIterable, Identifiable {
    /// Adaptive mode — the engine picks the exercise type and word size
    /// based on the child's mastery instead of a fixed difficulty.
    case auto
    case all
    /// Picture matching. (Was the "Listen & Pick Letter" tier until that mode
    /// was removed; a stored "medium" selection falls back via rawValue init.)
    case easy
    case hard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "Auto"
        case .all: return "All"
        case .easy: return "Easy"
        case .hard: return "Hard"
        }
    }

    var icon: String {
        switch self {
        case .auto: return "wand.and.stars"
        case .all: return "shuffle"
        case .easy: return "hand.thumbsup.fill"
        case .hard: return "flame.fill"
        }
    }

    func includes(_ type: ExerciseType) -> Bool {
        switch self {
        case .auto, .all: return type != .audioToLetter
        case .easy: return type == .wordToPicture
        case .hard: return type == .keyboard || type == .dragAndDrop
        }
    }
}

/// How a finished exercise went, reported by the activity views so the
/// adaptive engine can tell a clean solve from a struggle.
struct ActivityOutcome {
    var score: Int
    var hintPresses: Int = 0
    var wrongAttempts: Int = 0
    var usedTeaching: Bool = false

    /// A solve that should count as "the child struggled with this word".
    var wasStruggle: Bool {
        wrongAttempts >= 2 || hintPresses >= 2 || usedTeaching
    }
}

enum ExerciseType: String, Codable, CaseIterable {
    case keyboard = "Keyboard Typing"
    case dragAndDrop = "Drag & Drop"
    /// Removed mode. The case exists only so stores saved before build 10
    /// still decode — nothing creates or serves it, it's excluded from
    /// `allCases`, and MainView purges stored instances at launch.
    case audioToLetter = "Listen & Pick Letter"
    case wordToPicture = "Word to Picture"

    /// The playable/creatable types; hides the legacy decode-only case from
    /// every `allCases`-driven UI (e.g. the exercise type grid).
    static var allCases: [ExerciseType] { [.keyboard, .dragAndDrop, .wordToPicture] }

    var icon: String {
        switch self {
        case .keyboard:
            return "keyboard"
        case .dragAndDrop:
            return "hand.tap"
        case .audioToLetter:
            return "ear.fill"
        case .wordToPicture:
            return "photo.on.rectangle"
        }
    }
}

/// Parent-chosen input method for the hard (spelling) exercises. Replaces the
/// old `hardModeUsesDrag` toggle so new input systems can be added later.
enum SpellingInput: String, CaseIterable, Identifiable {
    case dragAndDrop
    case keyboard
    /// Picks drag & drop or keyboard at random for each new word.
    case mix

    var id: String { rawValue }

    /// Default for the `spellingInput` AppStorage key — carries over the old
    /// `hardModeUsesDrag` toggle for users who had set it.
    static var migratedDefault: String {
        UserDefaults.standard.bool(forKey: "hardModeUsesDrag")
            ? SpellingInput.dragAndDrop.rawValue
            : SpellingInput.keyboard.rawValue
    }

    var title: String {
        switch self {
        case .dragAndDrop: return "Drag & Drop"
        case .keyboard: return "Keyboard"
        case .mix: return "Mix"
        }
    }

    var caption: String {
        switch self {
        case .dragAndDrop: return "Easier — drag the letters into place"
        case .keyboard: return "Harder — type on the full keyboard"
        case .mix: return "A random one of the two for each word"
        }
    }

    var icon: String {
        switch self {
        case .dragAndDrop: return ExerciseType.dragAndDrop.icon
        case .keyboard: return ExerciseType.keyboard.icon
        case .mix: return "shuffle"
        }
    }
}

@Model
final class QuizExercise {
    var questionFormat: QuestionFormat
    var module: QuizModule?

    var questionAssetImg: String?

    var hint: String?
    var languageCode: String?

    var answer: String?

    // Multiple choice options (used for wordToPicture exercises)
    var options: [String]?

    // Statistics tracking
    var correctAttempts: Int = 0
    var incorrectAttempts: Int = 0

    // Adaptive-engine signals. All defaulted/optional so existing stores
    // lightweight-migrate without a schema version bump.
    var lastAttemptAt: Date? = nil
    var lastCorrectAt: Date? = nil
    /// Hints used on the most recent solve (0 = clean solve).
    var lastHintCount: Int = 0
    /// Correct solves in a row; reset when the word is missed.
    var consecutiveCorrect: Int = 0
    /// Times guided teaching fired for this word (feeds the mini-lesson escalation later).
    var teachingCount: Int = 0


    /// Single source of truth for "mastered" outside the engine (HUD bar,
    /// AI pre-generation). Mirrors `ExerciseSnapshot.isMastered(asOf:)`:
    /// counters plus a freshness window — mastery older than
    /// `AdaptiveEngine.masteryFadeAge` no longer counts.
    func isMastered(asOf now: Date) -> Bool {
        guard consecutiveCorrect >= 2 && lastHintCount <= 1 else { return false }
        guard let anchor = lastCorrectAt ?? lastAttemptAt else { return true }
        return now.timeIntervalSince(anchor) <= AdaptiveEngine.masteryFadeAge
    }

    // Computed properties for statistics
    var totalAttempts: Int {
        correctAttempts + incorrectAttempts
    }
    
    var successRate: Double {
        guard totalAttempts > 0 else { return 0 }
        return Double(correctAttempts) / Double(totalAttempts)
    }
    
    var successPercentage: Int {
        Int(successRate * 100)
    }

    init(questionAssetImg: String?, hint: String?, answer: String?, languageCode: String? = nil, options: [String]? = nil, questionFomat: QuestionFormat, module: QuizModule?) {
        self.questionFormat = questionFomat
        self.questionAssetImg = questionAssetImg
        self.hint = hint
        self.answer = answer
        self.languageCode = languageCode
        self.options = options
        self.module = module
        self.correctAttempts = 0
        self.incorrectAttempts = 0
    }
    
    // Methods to record attempts
    func recordCorrectAttempt() {
        correctAttempts += 1
        consecutiveCorrect += 1
        let now = Date()
        lastAttemptAt = now
        lastCorrectAt = now
    }

    func recordIncorrectAttempt() {
        incorrectAttempts += 1
        consecutiveCorrect = 0
        lastAttemptAt = Date()
    }
}
