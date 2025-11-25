//
//  WordSet.swift
//  abc
//
//  Created by Ansis Atteka on 11/22/25.
//

import Foundation
import SwiftData
import SwiftUI

@Model
final class WordSet {
    var wordSetName: String
    var difficulty: Int = 0
    @Relationship(deleteRule: .cascade, inverse: \Word.wordSet) var words: [Word] = []

    init(wordSetName: String) {
        self.wordSetName = wordSetName
    }
}
