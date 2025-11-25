//
//  TutorSettings.swift
//  abc
//
//  Created by Ansis Atteka on 11/16/25.
//

import SwiftUI

struct TutorSettings: View {
    @AppStorage("pointsPerCorrectAnswer") private var pointsPerCorrectAnswer: Int = 50
    var body: some View {
        List {
            Section(header: Text("Points per correct answer")) {
                Stepper("Points: \(pointsPerCorrectAnswer)", value: $pointsPerCorrectAnswer, in: 0...1000)
            }
        }
    }
}

#Preview {
    TutorSettings()
}
