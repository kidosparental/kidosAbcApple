//
//  UserPreferences.swift
//  abc
//
//  Created by Ansis Atteka on 12/16/25.
//

import SwiftUI

/// A convenience structure for accessing user preferences set during onboarding
struct UserPreferences {
    
    /// Get the current difficulty level from UserDefaults
    static var difficulty: Difficulty {
        let stored = UserDefaults.standard.string(forKey: "userDifficulty") ?? "medium"
        return Difficulty(rawValue: stored.capitalized) ?? .medium
    }
    
    /// Get the selected language for word guessing
    static var guessingLanguage: String {
        UserDefaults.standard.string(forKey: "selectedLanguageForGuessing") ?? "en-US"
    }
    
    /// Check if speaker button should be shown
    static var showSpeakerButton: Bool {
        // Default to true if not set
        if UserDefaults.standard.object(forKey: "showSpeakerButton") == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: "showSpeakerButton")
    }
    
    /// Get the speaker language code
    static var speakerLanguageCode: String {
        UserDefaults.standard.string(forKey: "speakerLanguageCode") ?? "en-US"
    }
    
    /// Check if onboarding has been completed
    static var hasCompletedOnboarding: Bool {
        UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
    }
    
    /// Reset onboarding (useful for testing)
    static func resetOnboarding() {
        UserDefaults.standard.removeObject(forKey: "hasCompletedOnboarding")
    }
    
    /// Get all preferences as a dictionary (useful for debugging)
    static var allPreferences: [String: Any] {
        return [
            "difficulty": difficulty.rawValue,
            "guessingLanguage": guessingLanguage,
            "showSpeakerButton": showSpeakerButton,
            "speakerLanguageCode": speakerLanguageCode,
            "hasCompletedOnboarding": hasCompletedOnboarding
        ]
    }
}

/// Extension to use Difficulty with AppStorage more easily
extension Difficulty {
    /// Convert to lowercase string for AppStorage
    var storageValue: String {
        self.rawValue.lowercased()
    }
    
    /// Initialize from AppStorage string
    init(storageValue: String) {
        self = Difficulty(rawValue: storageValue.capitalized) ?? .medium
    }
}
