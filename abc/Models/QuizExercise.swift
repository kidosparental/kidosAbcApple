//
//  QuizExercise.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import Foundation
import SwiftData

enum PlayDifficulty: String, CaseIterable, Identifiable {
    case all
    case easy
    case medium
    case hard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All"
        case .easy: return "Easy"
        case .medium: return "Medium"
        case .hard: return "Hard"
        }
    }

    var icon: String {
        switch self {
        case .all: return "shuffle"
        case .easy: return "hand.thumbsup.fill"
        case .medium: return "star.fill"
        case .hard: return "flame.fill"
        }
    }

    func includes(_ type: ExerciseType) -> Bool {
        switch self {
        case .all: return true
        case .easy: return type == .audioToLetter
        case .medium: return type == .wordToPicture
        case .hard: return type == .keyboard || type == .dragAndDrop
        }
    }
}

enum ExerciseType: String, Codable, CaseIterable {
    case keyboard = "Keyboard Typing"
    case dragAndDrop = "Drag & Drop"
    case audioToLetter = "Listen & Pick Letter"
    case wordToPicture = "Word to Picture"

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

    // Multiple choice options (used for audioToLetter and wordToPicture exercises)
    var options: [String]?

    // Statistics tracking
    var correctAttempts: Int = 0
    var incorrectAttempts: Int = 0
    
    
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
    }
    
    func recordIncorrectAttempt() {
        incorrectAttempts += 1
    }
}
