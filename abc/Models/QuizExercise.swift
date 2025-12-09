//
//  QuizExercise.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import Foundation
import SwiftData

enum ExerciseType: String, Codable, CaseIterable {
    case keyboard = "Keyboard Typing"
    case dragAndDrop = "Drag & Drop"
    
    var icon: String {
        switch self {
        case .keyboard:
            return "keyboard"
        case .dragAndDrop:
            return "hand.tap"
        }
    }
}

@Model
final class QuizExercise {
    var exerciseTypeRaw: String = ExerciseType.keyboard.rawValue
    var module: QuizModule?

    var questionAssetImg: String?

    var hint: String?
    var languageCode: String?

    var answer: String?
    
    // Statistics tracking
    var correctAttempts: Int = 0
    var incorrectAttempts: Int = 0
    
    var exerciseType: ExerciseType {
        get {
            ExerciseType(rawValue: exerciseTypeRaw) ?? .keyboard
        }
        set {
            exerciseTypeRaw = newValue.rawValue
        }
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

    init(questionAssetImg: String?, hint: String?, answer: String?, languageCode: String? = nil, exerciseType: ExerciseType = .keyboard, module: QuizModule?) {
        self.questionAssetImg = questionAssetImg
        self.hint = hint
        self.answer = answer
        self.languageCode = languageCode
        self.exerciseTypeRaw = exerciseType.rawValue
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
