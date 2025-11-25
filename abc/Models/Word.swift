//
//  Item.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import Foundation
import SwiftData
import SwiftUI

@Model
final class Word {
    var word: String
    var imageData: Data?
    var wordSet: WordSet?

    init(word: String) {
        self.word = word
    }
}
