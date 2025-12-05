//
//  QuizModule.swift
//  abc
//
//  Created by Ansis Atteka on 12/2/25.
//

import Foundation
import SwiftData

@Model
class QuizModule {
    var title: String
    var order: Int

    @Relationship(deleteRule: .cascade, inverse: \QuizExercise.module)
    var exercises: [QuizExercise] = []

    init(title: String, order: Int = 0) {
        self.title = title
        self.order = order
    }
    
    // MARK: - Aggregated Statistics
    
    var totalCorrectAttempts: Int {
        exercises.reduce(0) { $0 + $1.correctAttempts }
    }
    
    var totalIncorrectAttempts: Int {
        exercises.reduce(0) { $0 + $1.incorrectAttempts }
    }
    
    var totalAttempts: Int {
        totalCorrectAttempts + totalIncorrectAttempts
    }
    
    var successRate: Double {
        guard totalAttempts > 0 else { return 0 }
        return Double(totalCorrectAttempts) / Double(totalAttempts)
    }
    
    var successPercentage: Int {
        Int(successRate * 100)
    }
    
    var exercisesWithAttempts: Int {
        exercises.filter { $0.totalAttempts > 0 }.count
    }
    
    var averageAttemptsPerExercise: Double {
        guard !exercises.isEmpty else { return 0 }
        return Double(totalAttempts) / Double(exercises.count)
    }
}
