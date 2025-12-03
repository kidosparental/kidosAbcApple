//
//  QuizExercise.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import Foundation
import SwiftData

@Model
final class QuizExercise {
    var questionAssetImg: String?
    var answer: String?
    var languageCode: String?
    var module: QuizModule?

    init(questionAssetImg: String?, answer: String?, languageCode: String? = nil, module: QuizModule?) {
        self.questionAssetImg = questionAssetImg
        self.answer = answer
        self.languageCode = languageCode
        self.module = module
    }
}
