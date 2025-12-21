# Onboarding Flow - Visual Guide

```
┌─────────────────────────────────────────────────────────────────┐
│                         APP LAUNCH                               │
│                                                                  │
│  Check: hasCompletedOnboarding in UserDefaults                  │
└────────────────────────┬────────────────────────────────────────┘
                         │
            ┌────────────┴────────────┐
            │                         │
         false                      true
            │                         │
            ▼                         ▼
    ┌───────────────┐         ┌──────────────┐
    │  ONBOARDING   │         │   MAIN APP   │
    │     VIEW      │         │     VIEW     │
    └───────┬───────┘         └──────────────┘
            │
            │
            ▼
┌───────────────────────────────────────────────────────────────┐
│                    STEP 1: LANGUAGE SELECTION                  │
│                                                                │
│  Icon: 🌐 (Blue)                                               │
│  Title: "Choose Language"                                      │
│                                                                │
│  Content:                                                      │
│  ┌──────────────────────────────────────┐                     │
│  │ 📋 Scrollable List                   │                     │
│  │                                       │                     │
│  │  ○ English (US)                      │                     │
│  │  ○ English (UK)                      │                     │
│  │  ● Spanish (Spain)     [selected]    │                     │
│  │  ○ French (France)                   │                     │
│  │  ... (22 languages total)            │                     │
│  └──────────────────────────────────────┘                     │
│                                                                │
│  Storage: selectedLanguageForGuessing = "es-ES"                │
│                                                                │
│  [           Continue            ]  ──────┐                   │
└───────────────────────────────────────────┼───────────────────┘
                                             │
                                             ▼
┌───────────────────────────────────────────────────────────────┐
│             STEP 2: DIFFICULTY & SPEAKER SETTINGS              │
│                                                                │
│  Icon: 🔊 (Green)                                              │
│  Title: "Configure Difficulty"                                │
│                                                                │
│  Content:                                                      │
│  ┌──────────────────────────────────────┐                     │
│  │ Difficulty Level                     │                     │
│  │                                       │                     │
│  │  ○ Easy - Extra hints                │                     │
│  │  ● Medium - Balanced   [selected]    │                     │
│  │  ○ Hard - Minimal help               │                     │
│  └──────────────────────────────────────┘                     │
│                                                                │
│  ┌──────────────────────────────────────┐                     │
│  │ Speaker Button                       │                     │
│  │                                       │                     │
│  │  [✓] Enable Speaker Button           │                     │
│  │                                       │                     │
│  │  Speaker Language: [Spanish (Spain)▼]│                     │
│  └──────────────────────────────────────┘                     │
│                                                                │
│  Storage:                                                      │
│    - userDifficulty = "medium"                                 │
│    - showSpeakerButton = true                                  │
│    - speakerLanguageCode = "es-ES"                             │
│                                                                │
│  [  Back  ]     [    Continue    ]  ──────┐                   │
└───────────────────────────────────────────┼───────────────────┘
                                             │
                                             ▼
┌───────────────────────────────────────────────────────────────┐
│              STEP 3: SCREEN TIME & FUN TIME APPS               │
│                                                                │
│  Icon: ⏳ (Purple)                                             │
│  Title: "Parental Controls"                                   │
│                                                                │
│  Content:                                                      │
│  ┌──────────────────────────────────────┐                     │
│  │ Screen Time Access                   │                     │
│  │                                       │                     │
│  │  [Authorize Screen Time]  ──────┐    │                     │
│  └──────────────────────────────────┼───┘                     │
│                                      │                         │
│                                      ▼                         │
│           ┌─────────────────────────────────────┐             │
│           │  CHILD OR INDIVIDUAL VIEW (sheet)   │             │
│           │                                      │             │
│           │  ○ Set up as Child Device            │             │
│           │  ● Set up as Independent Device      │             │
│           │                                      │             │
│           │  [        Next        ]              │             │
│           └──────────────┬──────────────────────┘             │
│                          │                                     │
│                          │ Authorization granted              │
│                          ▼                                     │
│  ┌──────────────────────────────────────┐                     │
│  │ Fun Time Apps                        │                     │
│  │                                       │                     │
│  │  ✓ Authorized                        │                     │
│  │                                       │                     │
│  │  [Select Apps & Websites]  ──────┐   │                     │
│  └──────────────────────────────────┼───┘                     │
│                                      │                         │
│                                      ▼                         │
│           ┌─────────────────────────────────────┐             │
│           │  FAMILY ACTIVITY PICKER (system)    │             │
│           │                                      │             │
│           │  Select apps, categories, websites  │             │
│           │  for "fun time" rewards              │             │
│           └──────────────────────────────────────┘             │
│                                                                │
│  Storage: FamilyActivitySelection (via saveSelection())        │
│                                                                │
│  [        Get Started        ]  ──────┐                       │
│                                        │                       │
│  [         ← Back          ]           │                       │
└────────────────────────────────────────┼───────────────────────┘
                                         │
                                         │ Sets hasCompletedOnboarding = true
                                         ▼
                                  ┌──────────────┐
                                  │   MAIN APP   │
                                  │     VIEW     │
                                  └──────────────┘
```

## Progress Indicators

Throughout the flow, users see visual progress at the top:

```
Step 1:  ● ○ ○    (Language)
Step 2:  ● ● ○    (Difficulty & Speaker)
Step 3:  ● ● ●    (Screen Time)
```

## Data Flow

```
User Input → @State (temporary) → @AppStorage (persistent)
            │
            └──→ OnboardingView local state
                      │
                      ├──→ Step 1: language selection
                      ├──→ Step 2: speaker settings  
                      └──→ Step 3: app selection
                           │
                           └──→ On "Get Started": Save all → Main App
```

## Storage Keys

| Step | Key | Type | Example Value |
|------|-----|------|---------------|
| 1 | `selectedLanguageForGuessing` | String | `"es-ES"` |
| 2 | `userDifficulty` | String | `"medium"` |
| 2 | `showSpeakerButton` | Bool | `true` |
| 2 | `speakerLanguageCode` | String | `"es-ES"` |
| 3 | Screen Time authorization | N/A | (via FamilyControls) |
| 3 | Fun time apps | Data | (via kidosAbcFmwrk) |
| - | `hasCompletedOnboarding` | Bool | `true` |

## Re-Running Onboarding

```
Main App → Settings → "Run Onboarding Again"
                          │
                          ▼
                   Full onboarding flow
                   (as fullScreenCover)
                          │
                          │ User can update any setting
                          ▼
                   Back to Main App
```

## Integration Points

### With Existing Code

1. **ChildOrIndividualView** - Reused for Screen Time setup
2. **AuthorizationCenter.shared** - FamilyControls authorization
3. **FamilyActivityPicker** - System picker for apps/websites
4. **kidosAbcFmwrk** - Helper functions:
   - `saveSelection()` - Save app selection
   - `getSavedSelection()` - Load app selection
   - `applyRestrictions()` - Apply blocking rules
   - `clearAllRestrictions()` - Remove all blocks

### New Code

1. **OnboardingView** - Complete 3-step wizard
2. **UserPreferences** - Convenience accessors
3. **Difficulty enum** - Difficulty level definition
4. **OnboardingUsageExamples** - Usage patterns

## Animation Flow

```
Step 1 → Step 2:  Slide left + fade
Step 2 → Step 3:  Slide left + fade
Step 3 → Back:    Slide right + fade

Selection changes: Spring animation (0.3s, 70% damping)
Button taps:       Scale + opacity
```

## User Experience

### Time to Complete
- **Step 1**: ~10 seconds (quick language selection)
- **Step 2**: ~20 seconds (difficulty + speaker settings)
- **Step 3**: ~30-60 seconds (authorization + app selection)
- **Total**: ~1-2 minutes

### Can User Skip?
- **No** - Onboarding is required on first launch
- **But**: User can complete quickly with defaults
- **Later**: Can update settings anytime from Settings → "Run Onboarding Again"

### What Happens if User Closes App Mid-Onboarding?
- **Current behavior**: Starts from beginning
- **Enhancement idea**: Save `currentStep` to resume where they left off
