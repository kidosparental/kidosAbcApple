//
//  OnboardingUsageExamples.swift
//  abc
//
//  Created by Ansis Atteka on 12/16/25.
//
//  This file contains examples of how to use the onboarding preferences
//  throughout your app. You can delete this file once you understand the patterns.
//

import SwiftUI
import AVFoundation

// MARK: - Example 1: Using Difficulty in Exercise Generation

extension SettingsView {
    /// Example: Generate exercises based on difficulty
    func generateExercisesForDifficulty() {
        let difficulty = UserPreferences.difficulty
        
        switch difficulty {
        case .easy:
            // Generate easier exercises with more hints
            print("Generating easy exercises with extra hints")
            // selectedExerciseType = .dragAndDrop  // Easier input method
            
        case .medium:
            // Standard exercises
            print("Generating medium difficulty exercises")
            
        case .hard:
            // More challenging exercises
            print("Generating hard exercises with minimal hints")
        }
    }
}

// MARK: - Example 2: Using Language Preference

extension QuizExercise {
    /// Example: Create exercise with user's preferred language
    static func createWithUserLanguage(word: String, module: QuizModule) -> QuizExercise {
        // Convert string to array of characters and join with spaces
        let hintString = word.uppercased().map { String($0) }.joined(separator: " ")
        
        return QuizExercise(
            questionAssetImg: word,
            hint: hintString,
            answer: word,
            languageCode: UserPreferences.guessingLanguage,  // Use onboarding language
            questionFomat: QuestionFormat(showPicture: true, showSpeaker: true, exerciseTypeRaw: ExerciseType.keyboard),
            module: module
        )
    }
}

// MARK: - Example 3: Speaker Button in Exercise Views

struct ExampleExerciseView: View {
    let exercise: QuizExercise
    
    // Read speaker preferences from AppStorage
    @AppStorage("showSpeakerButton") private var showSpeaker = true
    @AppStorage("speakerLanguageCode") private var speakerLanguage: String = "en-US"
    
    var body: some View {
        VStack {
            Text(exercise.answer ?? "")
            
            // Only show speaker button if enabled in onboarding
            if showSpeaker, let answer = exercise.answer {
                Button {
                    speakWord(answer, languageCode: speakerLanguage)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.title)
                        .foregroundColor(.blue)
                        .padding()
                        .background(Circle().fill(.white.opacity(0.2)))
                }
            }
        }
    }
    
    /// Speak the word using AVSpeechSynthesizer
    func speakWord(_ word: String, languageCode: String) {
        let utterance = AVSpeechUtterance(string: word)
        utterance.voice = AVSpeechSynthesisVoice(language: "lv-LV")
        utterance.rate = 0.4  // Slower for learning
        
        let synthesizer = AVSpeechSynthesizer()
        synthesizer.speak(utterance)
    }
}

// MARK: - Example 4: Adjusting Hints Based on Difficulty

extension QuizExercise {
    /// Get hint text adjusted for user's difficulty level
    var adjustedHint: String {
        let difficulty = UserPreferences.difficulty
        
        // Safely unwrap the answer property
        guard let answerText = answer else {
            return "Type the word"
        }
        
        switch difficulty {
        case .easy:
            // Show all letters separated
            return answerText.uppercased().map { String($0) }.joined(separator: " ")
            
        case .medium:
            // Show some letters
            let letters = Array(answerText)
            let showCount = letters.count / 2
            let revealed = letters.prefix(showCount)
                .map { String($0).uppercased() }
                .joined(separator: " ")
            let hidden = String(repeating: "_ ", count: letters.count - showCount)
            return revealed + " " + hidden
            
        case .hard:
            // Just show length
            return String(repeating: "_ ", count: answerText.count).trimmingCharacters(in: .whitespaces)
        }
    }
}

// MARK: - Example 5: Checking if Onboarding is Complete

struct ExampleRootView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    
    var body: some View {
        Group {
            if hasCompletedOnboarding {
                // Show main app
                MainView()
            } else {
                // Show onboarding
                OnboardingView()
            }
        }
    }
}

// MARK: - Example 6: Debug View for Testing

struct PreferencesDebugView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("selectedLanguageForGuessing") private var language = "en-US"
    @AppStorage("showSpeakerButton") private var showSpeaker = true
    @AppStorage("speakerLanguageCode") private var speakerLanguage = "en-US"
    @AppStorage("userDifficulty") private var difficulty = "medium"
    
    var body: some View {
        List {
            Section("Current Preferences") {
                LabeledContent("Onboarding Complete", value: hasCompletedOnboarding ? "Yes" : "No")
                LabeledContent("Language", value: language)
                LabeledContent("Difficulty", value: difficulty.capitalized)
                LabeledContent("Speaker Enabled", value: showSpeaker ? "Yes" : "No")
                LabeledContent("Speaker Language", value: speakerLanguage)
            }
            
            Section("Actions") {
                Button("Reset Onboarding") {
                    UserPreferences.resetOnboarding()
                }
                .foregroundColor(.red)
                
                Button("Print All Preferences") {
                    print(UserPreferences.allPreferences)
                }
            }
        }
        .navigationTitle("Preferences Debug")
    }
}

// MARK: - Example 7: Conditional Content Based on Difficulty

struct ExampleLearningView: View {
    let word: String
    
    var body: some View {
        VStack(spacing: 20) {
            Text(word)
                .font(.largeTitle)
            
            // Show different UI based on difficulty
            switch UserPreferences.difficulty {
            case .easy:
                // Show image + word + audio button
                EasyModeUI(word: word)
                
            case .medium:
                // Show image + partial hint
                MediumModeUI(word: word)
                
            case .hard:
                // Only show image
                HardModeUI(word: word)
            }
        }
    }
}

struct EasyModeUI: View {
    let word: String
    
    var body: some View {
        VStack {
            Text("Easy Mode: All Hints Visible")
                .font(.caption)
                .foregroundColor(.green)
            
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
            
            Text(word.uppercased())
                .font(.title2)
                .tracking(5)
        }
    }
}

struct MediumModeUI: View {
    let word: String
    
    var body: some View {
        VStack {
            Text("Medium Mode: Partial Hints")
                .font(.caption)
                .foregroundColor(.orange)
            
            Image(systemName: "star.circle.fill")
                .foregroundColor(.orange)
        }
    }
}

struct HardModeUI: View {
    let word: String
    
    var body: some View {
        VStack {
            Text("Hard Mode: No Hints")
                .font(.caption)
                .foregroundColor(.red)
            
            Image(systemName: "flame.fill")
                .foregroundColor(.red)
        }
    }
}

// MARK: - Example 8: Settings View with Preferences

struct PreferencesSettingsView: View {
    @AppStorage("selectedLanguageForGuessing") private var language = "en-US"
    @AppStorage("showSpeakerButton") private var showSpeaker = true
    @AppStorage("speakerLanguageCode") private var speakerLanguage = "en-US"
    @AppStorage("userDifficulty") private var difficulty = "medium"
    
    var body: some View {
        Form {
            Section("Language") {
                Picker("Word Language", selection: $language) {
                    Text("English (US)").tag("en-US")
                    Text("Spanish").tag("es-ES")
                    Text("French").tag("fr-FR")
                    // Add more...
                }
            }
            
            Section("Difficulty") {
                Picker("Level", selection: $difficulty) {
                    Text("Easy").tag("easy")
                    Text("Medium").tag("medium")
                    Text("Hard").tag("hard")
                }
                .pickerStyle(.segmented)
            }
            
            Section("Audio") {
                Toggle("Show Speaker Button", isOn: $showSpeaker)
                
                if showSpeaker {
                    Picker("Speaker Language", selection: $speakerLanguage) {
                        Text("English (US)").tag("en-US")
                        Text("Spanish").tag("es-ES")
                        Text("French").tag("fr-FR")
                        // Add more...
                    }
                }
            }
        }
        .navigationTitle("Preferences")
    }
}

// MARK: - Previews

#Preview("Debug View") {
    NavigationStack {
        PreferencesDebugView()
    }
}

#Preview("Settings View") {
    NavigationStack {
        PreferencesSettingsView()
    }
}

#Preview("Easy Mode") {
    ExampleLearningView(word: "CAT")
}
