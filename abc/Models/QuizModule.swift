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
}
