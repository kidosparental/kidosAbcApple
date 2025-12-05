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
    var questionAssetImg: String?
    var answer: String?
    var languageCode: String?
    var exerciseTypeRaw: String = ExerciseType.keyboard.rawValue
    var module: QuizModule?
    
    var exerciseType: ExerciseType {
        get {
            ExerciseType(rawValue: exerciseTypeRaw) ?? .keyboard
        }
        set {
            exerciseTypeRaw = newValue.rawValue
        }
    }

    init(questionAssetImg: String?, answer: String?, languageCode: String? = nil, exerciseType: ExerciseType = .keyboard, module: QuizModule?) {
        self.questionAssetImg = questionAssetImg
        self.answer = answer
        self.languageCode = languageCode
        self.exerciseTypeRaw = exerciseType.rawValue
        self.module = module
    }
}
