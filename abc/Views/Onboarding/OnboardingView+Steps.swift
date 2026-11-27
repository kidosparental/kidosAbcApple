//
//  OnboardingView+Steps.swift
//  abc
//
//  The four onboarding screens: language, curriculum choice, learning
//  options, and Screen Time setup. State lives in OnboardingView.swift.
//

import SwiftUI
import FamilyControls
import kidosAbcFmwrk

extension OnboardingView {

    // MARK: - Step 1: Language Selection

    var languageSelectionStep: some View {
        VStack(spacing: 24) {
            // Header
            VStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 22)
                        .fill(Color.blue.opacity(0.3))
                        .frame(width: 100, height: 100)
                        .overlay(
                            RoundedRectangle(cornerRadius: 22)
                                .stroke(Color.blue, lineWidth: 2)
                        )

                    Image(systemName: "globe")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 50)
                        .foregroundColor(.blue)
                }
                .shadow(radius: 10)

                Text("Choose Language")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)

                Text("Select the language for word guessing exercises")
                    .font(.subheadline)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .padding(.top, 20)

            // Language List
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(supportedLanguages, id: \.code) { language in
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                selectedLanguageForGuessing = language.code
                            }
                        } label: {
                            HStack {
                                Text(language.name)
                                    .font(.body)
                                    .foregroundStyle(.white)

                                Spacer()

                                if selectedLanguageForGuessing == language.code {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.blue)
                                        .font(.title3)
                                }
                            }
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color(red: 0.18, green: 0.18, blue: 0.20))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(
                                                selectedLanguageForGuessing == language.code ? Color.blue : Color.clear,
                                                lineWidth: 2
                                            )
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }

            Spacer()

            // Next Button
            Button {
                withAnimation(.spring()) {
                    currentStep = 2
                }
            } label: {
                Text("Continue")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 55)
                    .background(Color.blue)
                    .cornerRadius(30)
            }
            .padding(.horizontal)
            .padding(.bottom, 20)
        }
    }

    // MARK: - Step 2: Content Generation

    var contentGenerationStep: some View {
        VStack(spacing: 16) {
            // Simple header
            Text("Create Curriculum")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .padding(.top, 20)

            ScrollView {
                VStack(spacing: 16) {
                    // Choice: Default vs Custom
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Curriculum Type")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding(.horizontal)

                        VStack(spacing: 12) {
                            curriculumChoiceButton(
                                choice: .defaultTyping,
                                icon: "sparkles",
                                iconColor: .green,
                                title: "Default Typing Curriculum",
                                subtitle: "Pre-made 20 modules with 200 exercises"
                            )

                            curriculumChoiceButton(
                                choice: .defaultMultipleChoice,
                                icon: "checklist",
                                iconColor: .purple,
                                title: "Default Multiple Choice Curriculum",
                                subtitle: "20 modules with picture-match and spelling exercises"
                            )

                            curriculumChoiceButton(
                                choice: .custom,
                                icon: "pencil.and.list.clipboard",
                                iconColor: .orange,
                                title: "Create Your Own",
                                subtitle: "Start with empty curriculum"
                            )
                        }
                        .padding(.horizontal)
                    }

                    // Show curriculum preview only if a default curriculum is selected
                    if curriculumChoice.isDefault {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Curriculum Modules")
                                .font(.headline)
                                .foregroundColor(.white)
                                .padding(.horizontal)

                            VStack(spacing: 8) {
                                // Get the curriculum for the selected language
                                if let curriculum = typingCurricula[selectedLanguageForGuessing] {
                                    ForEach(curriculum, id: \.id) { level in
                                        VStack(alignment: .leading, spacing: 8) {
                                            HStack {
                                                Text("Level \(level.id)")
                                                    .font(.caption)
                                                    .fontWeight(.semibold)
                                                    .foregroundColor(.blue)
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 4)
                                                    .background(
                                                        Capsule()
                                                            .fill(Color.blue.opacity(0.2))
                                                    )

                                                Text(level.title)
                                                    .font(.subheadline)
                                                    .fontWeight(.semibold)
                                                    .foregroundColor(.white)

                                                Spacer()

                                                Text("\(level.words.count) words")
                                                    .font(.caption)
                                                    .foregroundColor(.gray)
                                            }

                                            Text(level.words.map { $0.display }.joined(separator: ", "))
                                                .font(.caption)
                                                .foregroundColor(.gray)
                                                .lineLimit(2)
                                        }
                                        .padding()
                                        .background(
                                            RoundedRectangle(cornerRadius: 12)
                                                .fill(Color(red: 0.18, green: 0.18, blue: 0.20))
                                        )
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    } else {
                        // Message for custom curriculum
                        VStack(spacing: 12) {
                            Image(systemName: "folder.badge.plus")
                                .font(.system(size: 48))
                                .foregroundStyle(.orange)
                                .padding(.top, 20)

                            Text("Start Fresh")
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)

                            Text("You can create your own modules and exercises later in Settings")
                                .font(.subheadline)
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 32)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .padding(.vertical)
            }

            Spacer()

            // Navigation Buttons
            HStack(spacing: 12) {
                Button {
                    withAnimation(.spring()) {
                        currentStep = 1
                    }
                } label: {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 55)
                    .background(Color.gray.opacity(0.3))
                    .cornerRadius(30)
                }

                Button {
                    // Don't generate content yet - just proceed to configure settings
                    withAnimation(.spring()) {
                        currentStep = 3
                    }
                } label: {
                    Text("Continue")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .background(Color.blue)
                        .cornerRadius(30)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 20)
        }
    }

    // MARK: - Step 3: Learning Options

    var difficultyAndSpeakerStep: some View {
        VStack(spacing: 0) {
            // Compact header - no large icon
            Text("Learning Difficulty")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .padding(.top, 20)
                .padding(.bottom, 16)

            Form {
                // 1. Visual Hints Section
                Section {
                    Toggle(isOn: $questionFormat.showPicture) {
                        HStack(spacing: 12) {
                            Image(systemName: "photo.fill")
                                .foregroundStyle(.blue)
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Show Picture")
                                    .font(.body)
                                Text("Display images to help identify words")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .tint(.blue)
                } header: {
                    Text("Visual Hints")
                }

                // 2. Audio Assistance Section
                Section {
                    Toggle(isOn: $questionFormat.showSpeaker) {
                        HStack(spacing: 12) {
                            Image(systemName: "speaker.wave.2.fill")
                                .foregroundStyle(.green)
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Show Speaker Button")
                                    .font(.body)
                                Text("Enable text-to-speech pronunciation")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .tint(.blue)
                } header: {
                    Text("Audio Assistance")
                }

                // 3. Exercise Type Section
                Section {
                    // Keyboard option
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            questionFormat.exerciseTypeRaw = .keyboard
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: ExerciseType.keyboard.icon)
                                .font(.title3)
                                .foregroundStyle(.blue)
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Keyboard Typing")
                                    .font(.body)
                                    .fontWeight(.medium)
                                    .foregroundColor(.primary)
                                Text("Type words using the keyboard")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Image(systemName: questionFormat.exerciseTypeRaw == .keyboard ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(questionFormat.exerciseTypeRaw == .keyboard ? .blue : .gray)
                                .font(.title3)
                        }
                    }

                    // Drag and Drop option
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            questionFormat.exerciseTypeRaw = .dragAndDrop
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: ExerciseType.dragAndDrop.icon)
                                .font(.title3)
                                .foregroundStyle(.green)
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Drag and Drop")
                                    .font(.body)
                                    .fontWeight(.medium)
                                    .foregroundColor(.primary)
                                Text("Drag letters to spell words")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Image(systemName: questionFormat.exerciseTypeRaw == .dragAndDrop ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(questionFormat.exerciseTypeRaw == .dragAndDrop ? .blue : .gray)
                                .font(.title3)
                        }
                    }
                } header: {
                    Text("Exercise Type")
                } footer: {
                    Text("Choose how your child will practice spelling words")
                }
            }
            .scrollContentBackground(.hidden)

            // Navigation Buttons
            HStack(spacing: 12) {
                Button {
                    withAnimation(.spring()) {
                        currentStep = 2
                    }
                } label: {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 55)
                    .background(Color.gray.opacity(0.3))
                    .cornerRadius(30)
                }

                Button {
                    // Now generate content with the configured questionFormat
                    if curriculumChoice.isDefault {
                        generateCurriculumContent()
                        // Wait for content generation, then proceed
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            withAnimation(.spring()) {
                                currentStep = 4
                            }
                        }
                    } else {
                        // No content generation needed, proceed immediately
                        withAnimation(.spring()) {
                            currentStep = 4
                        }
                    }
                } label: {
                    HStack {
                        if isGeneratingContent {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                            Text("Generating...")
                        } else {
                            Text("Continue")
                        }
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 55)
                    .background(isGeneratingContent ? Color.gray : Color.blue)
                    .cornerRadius(30)
                }
                .disabled(isGeneratingContent)
            }
            .padding(.horizontal)
            .padding(.bottom, 20)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.11, green: 0.11, blue: 0.12), Color(red: 0.05, green: 0.05, blue: 0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
    }

    // MARK: - Step 4: Screen Time Setup

    var screenTimeSetupStep: some View {
        VStack(spacing: 24) {
            // Header
            VStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 22)
                        .fill(Color.purple.opacity(0.3))
                        .frame(width: 100, height: 100)
                        .overlay(
                            RoundedRectangle(cornerRadius: 22)
                                .stroke(Color.purple, lineWidth: 2)
                        )

                    Image(systemName: "hourglass")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 50)
                        .foregroundColor(.purple)
                }
                .shadow(radius: 10)

                Text("Parental Controls")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)

                Text("Set up Screen Time and fun time rewards")
                    .font(.subheadline)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .padding(.top, 20)

            ScrollView {
                VStack(spacing: 16) {
                    // Screen Time Authorization Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Screen Time Access")
                            .font(.headline)
                            .foregroundColor(.white)

                        if ac.authorizationStatus == .approved {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                Text("Authorized")
                                    .foregroundColor(.white)
                                Spacer()
                            }
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.green.opacity(0.2))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color.green, lineWidth: 2)
                                    )
                            )
                        } else {
                            Button {
                                isChildOrIndividualSheet = true
                            } label: {
                                HStack {
                                    Image(systemName: "lock.shield.fill")
                                        .foregroundStyle(.purple)
                                    Text("Authorize Screen Time")
                                        .foregroundColor(.white)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(.gray)
                                }
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color(red: 0.18, green: 0.18, blue: 0.20))
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        Text("Required to manage app access as rewards")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .padding(.horizontal)

                    // Fun Time Apps Selection
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Fun Time Apps")
                            .font(.headline)
                            .foregroundColor(.white)

                        Button {
                            if ac.authorizationStatus == .approved {
                                self.selection = getSavedSelection() ?? FamilyActivitySelection()
                                isPickerPresented = true
                            } else {
                                errorMessage = "Please authorize Screen Time access first"
                                isErrorAlertPresented = true
                            }
                        } label: {
                            HStack {
                                Image(systemName: "app.badge")
                                    .foregroundStyle(.blue)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Select Apps & Websites")
                                        .foregroundColor(.white)

                                    let count = selection.applicationTokens.count + selection.categoryTokens.count + selection.webDomainTokens.count
                                    if count > 0 {
                                        Text("\(count) items selected")
                                            .font(.caption)
                                            .foregroundColor(.green)
                                    } else {
                                        Text("No apps selected yet")
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                    }
                                }

                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.gray)
                            }
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color(red: 0.18, green: 0.18, blue: 0.20))
                            )
                        }
                        .buttonStyle(.plain)

                        Text("These apps will be blocked until your child earns points")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .padding(.horizontal)

                    // AI word-set review preference — asked once, changeable
                    // later in Settings. Only shown when Apple Intelligence
                    // is available on this device.
                    if #available(iOS 26.0, *) {
                        if ModuleGenerator.isAvailable {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("AI Word Sets")
                                    .font(.headline)
                                    .foregroundColor(.white)

                                Toggle(isOn: $reviewAIModules) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Review new word sets first")
                                            .foregroundColor(.white)
                                        Text("The app can make fresh word sets at your child's level. With this on, new sets wait for your approval in Settings.")
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                    }
                                }
                                .tint(.blue)
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color(red: 0.18, green: 0.18, blue: 0.20))
                                )
                            }
                            .padding(.horizontal)
                        }
                    }
                }
            }

            Spacer()

            // Navigation Buttons
            HStack(spacing: 12) {
                Button {
                    withAnimation(.spring()) {
                        currentStep = 3
                    }
                } label: {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 55)
                    .background(Color.gray.opacity(0.3))
                    .cornerRadius(30)
                }

                Button {
                    // Complete onboarding
                    completeOnboarding()
                } label: {
                    HStack {
                        if isGeneratingContent {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                            Text("Setting up...")
                        } else {
                            Text(ac.authorizationStatus == .approved ? "Finish" : "Skip")
                        }
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 55)
                    .background(isGeneratingContent ? Color.gray : Color.blue)
                    .cornerRadius(30)
                }
                .disabled(isGeneratingContent)
            }
            .padding(.horizontal)
            .padding(.bottom, 20)
        }
    }

    // MARK: - Shared pieces

    @ViewBuilder
    func curriculumChoiceButton(choice: CurriculumChoice, icon: String, iconColor: Color, title: String, subtitle: String) -> some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                curriculumChoice = choice
            }
        } label: {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(iconColor)
                    .frame(width: 30)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.body)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.gray)
                }

                Spacer()

                Image(systemName: curriculumChoice == choice ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(curriculumChoice == choice ? .blue : .gray)
                    .font(.title3)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(red: 0.18, green: 0.18, blue: 0.20))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(curriculumChoice == choice ? Color.blue : Color.clear, lineWidth: 2)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}
