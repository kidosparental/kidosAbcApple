# Kidos ABC & Parental Controls

An iPhone and iPad app that teaches young children to read and spell, and lets them trade the points they earn for time in apps their parents have blocked.

## How it works

1. A parent goes through onboarding: picks a language and curriculum, and optionally chooses apps to block with Apple Screen Time.
2. The child plays word exercises and earns points (50 per correct answer by default; hints can reduce the award).
3. Points buy unlocked time: 15 minutes for 900 points or 30 minutes for 1800. The apps are blocked again when the time is up.

Settings sit behind a multiplication question to keep children out.

## Features

- **Exercises:** match a word to its picture (Easy), or spell it by drag and drop or keyboard (Hard).
- **Auto difficulty (default):** picks the next word from the child's history. It brings back tricky words, serves an easy win after a rough patch, unlocks longer words gradually, and hides the picture once everything is mastered.
- **Mini-lessons:** a short tap-along lesson for a word the child keeps getting stuck on.
- **Custom content:** parents can add modules and exercises, including their own photos.
- **AI word sets:** themed sets generated on device with Apple's Foundation Models. The model can only pick from a vetted word list, and sets can be held for parent review.
- **Languages:** built-in curricula for US English and Latvian. More languages are available for text-to-speech.

## Requirements

- Xcode 26 or later (the project is currently built with 26.6)
- iOS 17.6 or later to run the app; the test target needs an iOS 26.5 simulator
- iOS 26 and a device with Apple Intelligence for AI word sets and personalized lesson lines. Everything else works without them.
- For Screen Time features, a signing team with the Family Controls capability and the App Group `group.com.kidosparental.abc`

There are no third-party dependencies.

## Build and test

Open `abc.xcodeproj`, select the `abc` scheme, and run. Use a real device to check app blocking and unlocking.

To run the unit tests from the command line:

```sh
xcodebuild test \
  -project abc.xcodeproj \
  -scheme abc \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -parallel-testing-enabled NO
```

## Project layout

| Path | Contents |
| --- | --- |
| `abc/Models` | SwiftData models (`QuizModule`, `QuizExercise`) and `AdaptiveEngine`, which chooses exercises in Auto mode |
| `abc/Curriculum` | Built-in word lists and the emoji used when a word has no picture |
| `abc/AI` | On-device word set and lesson generation, plus validation of the model's output |
| `abc/Views` | Screens: game loop (`MainView*`), activities, lessons, onboarding, rewards, settings |
| `abc/Helpers` | Image loading and the parent gate |
| `abcTests` | Unit tests for the adaptive engine, word set validation, and lesson scripts |
| `kidosAbcFmwrk` | Screen Time code shared by the app and its extensions |
| `deviceActivityMonitor` | Extension that blocks apps again when reward time ends |
| `shieldConfiguration`, `shieldAction` | Extensions for the look and buttons of the "app blocked" screen |

## Things to know before changing code

- `AdaptiveEngine` has no SwiftData dependency and takes its random number generator as a parameter, so its rules can be unit tested. Keep it that way.
- The mastery rule exists in both `ExerciseSnapshot.isMastered` and `QuizExercise.isMastered`. Change them together.
- `ExerciseType.audioToLetter` is a removed mode. The case remains only so older saved data can still be decoded.
- The app and `deviceActivityMonitor` share the blocked-app selection through the App Group, so both need it in their entitlements.
