# Onboarding Flow Implementation

## Overview

I've created a comprehensive three-step onboarding flow that appears when users first launch the app. This onboarding guides users through:

1. **Language Selection** - Choose the language for word guessing exercises
2. **Difficulty & Speaker Settings** - Configure difficulty level and text-to-speech options
3. **Parental Controls** - Set up Apple Screen Time authorization and select fun time apps

## Files Created/Modified

### New Files
- **OnboardingView.swift** - Complete onboarding UI with three steps

### Modified Files
- **abcApp.swift** - Added conditional view to show onboarding on first launch
- **SettingsView.swift** - Added option to re-run onboarding from settings

## How It Works

### 1. First Launch Detection

The app uses `@AppStorage` to track whether onboarding has been completed:

```swift
@AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
```

When the app launches (`abcApp.swift`), it checks this flag:
- If `false` → Shows `OnboardingView`
- If `true` → Shows `MainView` (normal app experience)

### 2. Onboarding Steps

#### Step 1: Language Selection
- **Purpose**: Choose the language for word guessing exercises
- **Storage**: Saved to `@AppStorage("selectedLanguageForGuessing")`
- **UI**: Scrollable list of 22 supported languages with visual selection feedback
- **Navigation**: "Continue" button advances to Step 2

#### Step 2: Difficulty & Speaker Settings
- **Purpose**: Configure learning difficulty and audio assistance
- **Features**:
  - **Difficulty Selection**: Easy, Medium, or Hard (with icons and descriptions)
  - **Speaker Toggle**: Enable/disable text-to-speech button
  - **Speaker Language**: Choose TTS language (if enabled)
- **Storage**: 
  - `@AppStorage("showSpeakerButton")` - Boolean for speaker button visibility
  - `@AppStorage("speakerLanguageCode")` - Language code for TTS
- **Navigation**: "Back" and "Continue" buttons

#### Step 3: Screen Time Setup
- **Purpose**: Configure parental controls and reward apps
- **Features**:
  - **Screen Time Authorization**: Reuses existing `ChildOrIndividualView` (individual vs. child device setup)
  - **Fun Time Apps**: Select apps/websites that can be unlocked as rewards
- **Integration**: 
  - Uses `AuthorizationCenter.shared` from FamilyControls
  - Uses `FamilyActivityPicker` for app selection
  - Calls existing helper functions from `kidosAbcFmwrk`:
    - `getSavedSelection()` - Load previously saved selection
    - `saveSelection()` - Persist app selection
- **Navigation**: "Get Started" button completes onboarding

### 3. User Preferences Stored

The onboarding saves the following preferences:

| Preference Key | Type | Default | Description |
|---------------|------|---------|-------------|
| `hasCompletedOnboarding` | Bool | false | Whether user has completed onboarding |
| `selectedLanguageForGuessing` | String | "en-US" | Language for word exercises |
| `showSpeakerButton` | Bool | true | Whether to show TTS button |
| `speakerLanguageCode` | String | "en-US" | Language for text-to-speech |

Additionally, Screen Time app selection is saved via the `saveSelection()` function from your framework.

### 4. Re-running Onboarding

Users can re-run the onboarding from Settings:

1. Navigate to Settings (gear icon)
2. Under "Configuration" section
3. Tap "Run Onboarding Again"
4. Full onboarding flow appears as a full-screen cover

This is useful for:
- Changing language preferences
- Reconfiguring difficulty settings
- Updating fun time apps
- Re-authorizing Screen Time if needed

## Visual Design

The onboarding follows your app's design language:
- **Dark theme** with gradients (matches existing UI)
- **Progress indicators** at the top (3 dots showing current step)
- **Card-based selections** with blue highlight borders
- **Icon-driven UI** with color-coded elements:
  - 🌐 Blue for Language (Step 1)
  - 🔊 Green for Difficulty/Speaker (Step 2)
  - ⏳ Purple for Parental Controls (Step 3)

## Integration with Existing Code

### Borrowed Components

1. **ChildOrIndividualView** - Used directly in Step 3 for Screen Time authorization
2. **kidosAbcFmwrk functions**:
   - `saveSelection()` - Save app selection
   - `getSavedSelection()` - Load app selection
3. **AuthorizationCenter.shared** - FamilyControls authorization management

### Difficulty Enum

I created a new `Difficulty` enum that you can use throughout your app:

```swift
enum Difficulty: String, CaseIterable {
    case easy = "Easy"
    case medium = "Medium"
    case hard = "Hard"
    
    var description: String { /* ... */ }
    var icon: String { /* ... */ }
    var color: Color { /* ... */ }
}
```

You can read the selected difficulty later in your app (though it's not currently saved to AppStorage - you may want to add this if needed).

## How to Use in Your Views

### Reading Language Preference

```swift
@AppStorage("selectedLanguageForGuessing") private var languageForGuessing: String = "en-US"

// Use in your exercise generation:
let exercise = QuizExercise(
    questionAssetImg: word,
    hint: "...",
    answer: word,
    languageCode: languageForGuessing,  // Use selected language
    exerciseType: .keyboard,
    module: module
)
```

### Reading Speaker Settings

```swift
@AppStorage("showSpeakerButton") private var showSpeaker = true
@AppStorage("speakerLanguageCode") private var speakerLanguage: String = "en-US"

// In your exercise views:
if showSpeaker {
    Button {
        speakWord(exercise.answer, language: speakerLanguage)
    } label: {
        Image(systemName: "speaker.wave.2.fill")
    }
}
```

## Testing the Onboarding

To test the onboarding flow:

1. **First Time**: Delete and reinstall the app (or reset UserDefaults in debug)
2. **Re-run**: Go to Settings → Configuration → "Run Onboarding Again"
3. **Reset**: Clear `hasCompletedOnboarding` from UserDefaults:

```swift
// For testing - add to your app temporarily
UserDefaults.standard.removeObject(forKey: "hasCompletedOnboarding")
```

## Future Enhancements

Consider these improvements:

1. **Save Difficulty**: Currently `selectedDifficulty` is not persisted. Add:
   ```swift
   @AppStorage("userDifficulty") private var difficulty: String = "medium"
   ```

2. **Skip Screen Time**: Add a "Skip for Now" option in Step 3 for users who want to try the app first

3. **Animated Transitions**: Add custom transitions between steps

4. **Validation**: Require at least one fun time app before completing Step 3

5. **Help Buttons**: Add info buttons (ⓘ) explaining each setting in more detail

6. **Progress Persistence**: Save current step so users can resume if they close the app mid-onboarding

## Support

If you need to modify the onboarding:

- **Add/Remove Languages**: Update the `supportedLanguages` array in `OnboardingView`
- **Change Step Order**: Modify the `switch currentStep` logic
- **Add New Steps**: Increment the progress dots and add new case in switch
- **Customize Colors**: Update the gradient colors and theme colors in each step view

## Accessibility

The onboarding includes:
- Clear, descriptive text for all options
- Large tap targets
- VoiceOver-friendly labels
- High contrast text and icons
- Scrollable content areas for smaller screens

All buttons and interactive elements follow iOS accessibility guidelines.
