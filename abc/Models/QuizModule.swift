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

    // Raw value of PlayDifficulty (.easy, .medium, .hard, or nil for legacy/mixed modules)
    var difficulty: String?

    /// True for modules the user created themselves via "Add Module". These are
    /// grouped under their own "Custom Modules" section in Settings, kept apart
    /// from the built-in difficulty groups.
    var isCustom: Bool = false

    /// When false, the module is kept (and playable via "Practice this set")
    /// but the main activity loop skips it.
    var includeInLessons: Bool = true

    /// False while an AI-generated module waits for parent review. Unapproved
    /// modules are invisible to the main activity loop.
    var isApproved: Bool = true

    /// True for modules created by the on-device word-set generator.
    var generatedByAI: Bool = false

    /// When the module was created (only set for AI-generated modules).
    var createdAt: Date? = nil

    @Relationship(deleteRule: .cascade, inverse: \QuizExercise.module)
    var exercises: [QuizExercise] = []

    init(title: String, order: Int = 0, difficulty: String? = nil, isCustom: Bool = false) {
        self.title = title
        self.order = order
        self.difficulty = difficulty
        self.isCustom = isCustom
    }

    var playDifficulty: PlayDifficulty? {
        difficulty.flatMap { PlayDifficulty(rawValue: $0) }
    }

    /// Set of distinct difficulty buckets represented by this module's exercises
    private var presentDifficulties: Set<PlayDifficulty> {
        var set: Set<PlayDifficulty> = []
        for exercise in exercises {
            let type = exercise.questionFormat.exerciseTypeRaw
            if PlayDifficulty.easy.includes(type) { set.insert(.easy) }
            else if PlayDifficulty.medium.includes(type) { set.insert(.medium) }
            else if PlayDifficulty.hard.includes(type) { set.insert(.hard) }
        }
        return set
    }

    /// A legacy module with no explicit difficulty and exercises across multiple buckets
    var isMixed: Bool {
        playDifficulty == nil && presentDifficulties.count > 1
    }

    /// Derive a difficulty from the exercises inside (used for legacy modules without an explicit one)
    var derivedDifficulty: PlayDifficulty {
        if let stored = playDifficulty { return stored }
        var counts: [PlayDifficulty: Int] = [:]
        for exercise in exercises {
            let type = exercise.questionFormat.exerciseTypeRaw
            if PlayDifficulty.easy.includes(type) { counts[.easy, default: 0] += 1 }
            else if PlayDifficulty.medium.includes(type) { counts[.medium, default: 0] += 1 }
            else if PlayDifficulty.hard.includes(type) { counts[.hard, default: 0] += 1 }
        }
        return counts.max(by: { $0.value < $1.value })?.key ?? .hard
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
