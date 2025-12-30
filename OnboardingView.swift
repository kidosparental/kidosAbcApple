//
//  OnboardingView.swift
//  abc
//
//  Created by Ansis Atteka on 12/16/25.
//

import SwiftUI
import SwiftData
import FamilyControls
import kidosAbcFmwrk
import AVFoundation

struct OnboardingView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("selectedLanguageForGuessing") private var selectedLanguageForGuessing: String = "en-US"
    @AppStorage("showSpeakerButton") private var showSpeakerButton = true
    @AppStorage("speakerLanguageCode") private var speakerLanguageCode: String = "en-US"
    @AppStorage("userDifficulty") private var userDifficulty: String = "medium"
    
    @State private var currentStep = 1
    @State private var tempSpeakerEnabled = true
    @State private var tempSpeakerLanguage: String = "en-US"
    @State private var selectedExerciseType: ExerciseType = .keyboard
    
    // Content generation
    @State private var useDefaultCurriculum = true
    @State private var isGeneratingContent = false
    @State private var showCompletionMessage = false
    @State private var completionMessage = ""
    
    // Screen Time states
    @StateObject private var ac: AuthorizationCenter = AuthorizationCenter.shared
    @State private var isChildOrIndividualSheet = false
    @State private var isPickerPresented = false
    @State private var selection = FamilyActivitySelection()
    @State private var isErrorAlertPresented = false
    @State private var errorMessage = ""
    
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \QuizModule.order) private var quizModules: [QuizModule]
    @Query private var exercises: [QuizExercise]
    

    
    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [Color(red: 0.11, green: 0.11, blue: 0.12), Color(red: 0.05, green: 0.05, blue: 0.06)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Progress indicator
                HStack(spacing: 8) {
                    ForEach(1...4, id: \.self) { step in
                        Circle()
                            .fill(step <= currentStep ? Color.blue : Color.gray.opacity(0.3))
                            .frame(width: 10, height: 10)
                    }
                }
                .padding(.top, 20)
                .padding(.bottom, 16)
                
                // Content based on current step
                Group {
                    switch currentStep {
                    case 1:
                        languageSelectionStep
                    case 2:
                        contentGenerationStep
                    case 3:
                        difficultyAndSpeakerStep
                    case 4:
                        screenTimeSetupStep
                    default:
                        EmptyView()
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            }
        }
        .familyActivityPicker(
            isPresented: $isPickerPresented,
            selection: $selection
        )
        .onChange(of: selection) { newSelection in
            print("Fun time apps selected:")
            print("- \(newSelection.applicationTokens.count) apps")
            print("- \(newSelection.categoryTokens.count) categories")
            print("- \(newSelection.webDomainTokens.count) websites")
            saveSelection(newSelection)
        }
        .alert("Action Failed", isPresented: $isErrorAlertPresented) {
            Button("OK") { }
        } message: {
            Text(errorMessage)
        }
        .sheet(isPresented: $isChildOrIndividualSheet) {
            ChildOrIndividualView() { member in
                Task {
                    await requestAuthorization(member: member)
                    isChildOrIndividualSheet = false
                }
            }
        }
        .onAppear {
            // Initialize temp speaker language to match selected guessing language
            tempSpeakerLanguage = selectedLanguageForGuessing
        }
    }
    
    // MARK: - Step 1: Language Selection
    
    private var languageSelectionStep: some View {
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
    
    // MARK: - Step 2: Learning Options
    
    private var difficultyAndSpeakerStep: some View {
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
                    Toggle(isOn: .constant(true)) {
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
                    .disabled(true) // Always on for now
                    .opacity(0.6)
                } header: {
                    Text("Visual Hints")
                }
                
                // 2. Audio Assistance Section
                Section {
                    Toggle(isOn: $tempSpeakerEnabled) {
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
                    
                    if tempSpeakerEnabled {
                        Picker("Speaker Language", selection: $tempSpeakerLanguage) {
                            ForEach(supportedLanguages, id: \.code) { language in
                                Text(language.name).tag(language.code)
                            }
                        }
                        .pickerStyle(.menu)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                } header: {
                    Text("Audio Assistance")
                } footer: {
                    if tempSpeakerEnabled {
                        Text("The speaker will pronounce words in the selected language")
                    }
                }
                
                // 3. Exercise Type Section
                Section {
                    // Keyboard option
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            selectedExerciseType = .keyboard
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
                            
                            Image(systemName: selectedExerciseType == .keyboard ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selectedExerciseType == .keyboard ? .blue : .gray)
                                .font(.title3)
                        }
                    }
                    
                    // Drag and Drop option
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            selectedExerciseType = .dragAndDrop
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
                            
                            Image(systemName: selectedExerciseType == .dragAndDrop ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selectedExerciseType == .dragAndDrop ? .blue : .gray)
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
                    // Save speaker settings and move to step 4
                    showSpeakerButton = tempSpeakerEnabled
                    speakerLanguageCode = tempSpeakerLanguage
                    
                    withAnimation(.spring()) {
                        currentStep = 4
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
            .background(
                LinearGradient(
                    colors: [Color(red: 0.11, green: 0.11, blue: 0.12), Color(red: 0.05, green: 0.05, blue: 0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
    }
    
    // MARK: - Step 3: Content Generation
    
    private var contentGenerationStep: some View {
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
                            // Default Curriculum option
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                    useDefaultCurriculum = true
                                }
                            } label: {
                                HStack(spacing: 16) {
                                    Image(systemName: "sparkles")
                                        .font(.title2)
                                        .foregroundStyle(.green)
                                        .frame(width: 30)
                                    
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Use Default Curriculum")
                                            .font(.body)
                                            .fontWeight(.medium)
                                            .foregroundColor(.white)
                                        Text("Pre-made 20 modules with 200 exercises")
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: useDefaultCurriculum ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(useDefaultCurriculum ? .blue : .gray)
                                        .font(.title3)
                                }
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color(red: 0.18, green: 0.18, blue: 0.20))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(useDefaultCurriculum ? Color.blue : Color.clear, lineWidth: 2)
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                            
                            // Custom Curriculum option
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                    useDefaultCurriculum = false
                                }
                            } label: {
                                HStack(spacing: 16) {
                                    Image(systemName: "pencil.and.list.clipboard")
                                        .font(.title2)
                                        .foregroundStyle(.orange)
                                        .frame(width: 30)
                                    
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Create Your Own")
                                            .font(.body)
                                            .fontWeight(.medium)
                                            .foregroundColor(.white)
                                        Text("Start with empty curriculum")
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: !useDefaultCurriculum ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(!useDefaultCurriculum ? .blue : .gray)
                                        .font(.title3)
                                }
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color(red: 0.18, green: 0.18, blue: 0.20))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(!useDefaultCurriculum ? Color.blue : Color.clear, lineWidth: 2)
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal)
                    }
                    
                    // Show curriculum preview only if default is selected
                    if useDefaultCurriculum {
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
                    
                    // Status message
                    if showCompletionMessage {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text(completionMessage)
                                .font(.subheadline)
                                .foregroundColor(.white)
                        }
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.green.opacity(0.2))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.green, lineWidth: 1)
                                )
                        )
                        .padding(.horizontal)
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
                    if useDefaultCurriculum {
                        // Generate content first, then proceed
                        generateCurriculumContent()
                        // The transition to step 3 will happen after content is generated
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            withAnimation(.spring()) {
                                currentStep = 3
                            }
                        }
                    } else {
                        // No content generation needed, proceed immediately
                        withAnimation(.spring()) {
                            currentStep = 3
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
                            Text(getContinueButtonText())
                        }
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 55)
                    .background(getContinueButtonColor())
                    .cornerRadius(30)
                }
                .disabled(isGeneratingContent)
            }
            .padding(.horizontal)
            .padding(.bottom, 20)
        }
    }
    
    private func getContinueButtonText() -> String {
        return "Continue"
    }

    private func getContinueButtonColor() -> Color {
        return isGeneratingContent ? Color.gray : Color.blue
    }
    
    // MARK: - Step 4: Screen Time Setup
    
    private var screenTimeSetupStep: some View {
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
    
    // MARK: - Helper Methods
    
    private func generateCurriculumContent() {
        isGeneratingContent = true
        showCompletionMessage = false
        
        Task {
            await generateSampleContent()
            
            await MainActor.run {
                isGeneratingContent = false
                showCompletionMessage = true
            }
        }
    }
    
    private func completeOnboarding() {
        hasCompletedOnboarding = true
    }
    
    private func generateSampleContent() async {
        await MainActor.run {
            var addedModules = 0
            var addedExercises = 0
            
            // Get the curriculum for the selected language
            guard let curriculum = typingCurricula[selectedLanguageForGuessing] else {
                return
            }
            
            for level in curriculum {
                // Check if module already exists
                let existingModule = quizModules.first {
                    $0.title == level.title
                }
                
                let module: QuizModule
                if let existing = existingModule {
                    module = existing
                } else {
                    // Create new module
                    module = QuizModule(title: level.title, order: level.id - 1)
                    modelContext.insert(module)
                    addedModules += 1
                }
                
                // Add exercises to module
                for wordItem in level.words {
                    // Check if exercise already exists in this module with the same type
                    let exerciseExists = module.exercises.contains {
                        $0.answer == wordItem.display && $0.exerciseType == selectedExerciseType
                    }
                    
                    if !exerciseExists {
                        let newExercise = QuizExercise(
                            questionAssetImg: wordItem.asset,
                            hint: wordItem.display.uppercased().map { String($0) }.joined(separator: " "),
                            answer: wordItem.display,
                            languageCode: selectedLanguageForGuessing,
                            exerciseType: selectedExerciseType,
                            module: module
                        )
                        modelContext.insert(newExercise)
                        addedExercises += 1
                    }
                }
            }
            
            // Save the context
            do {
                try modelContext.save()
                
                var messages: [String] = []
                if addedModules > 0 {
                    messages.append("\(addedModules) module(s)")
                }
                if addedExercises > 0 {
                    messages.append("\(addedExercises) exercise(s)")
                }
                
                if !messages.isEmpty {
                    completionMessage = "Successfully added " + messages.joined(separator: " and ") + "!"
                } else {
                    completionMessage = "Content already exists! \(quizModules.count) modules with \(exercises.count) exercises."
                }
                
                print(completionMessage)
            } catch {
                completionMessage = "Error saving content: \(error.localizedDescription)"
                print(completionMessage)
            }
        }
    }
    
    private func requestAuthorization(member: FamilyControlsMember) async {
        do {
            try await ac.requestAuthorization(for: member)
        } catch {
            print("Failed to request authorization: \(error)")
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isErrorAlertPresented = true
            }
        }
    }
}

// MARK: - Difficulty Enum

enum Difficulty: String, CaseIterable {
    case easy = "Easy"
    case medium = "Medium"
    case hard = "Hard"
    
    var description: String {
        switch self {
        case .easy:
            return "Simplified exercises with extra hints"
        case .medium:
            return "Balanced challenge for most learners"
        case .hard:
            return "Advanced exercises with minimal help"
        }
    }
    
    var icon: String {
        switch self {
        case .easy:
            return "hand.thumbsup.fill"
        case .medium:
            return "star.fill"
        case .hard:
            return "flame.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .easy:
            return .green
        case .medium:
            return .orange
        case .hard:
            return .red
        }
    }
}

// MARK: - Difficulty Card View

struct DifficultyCard: View {
    let difficulty: Difficulty
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: difficulty.icon)
                    .font(.title2)
                    .foregroundStyle(difficulty.color)
                    .frame(width: 40)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(difficulty.rawValue)
                        .font(.headline)
                        .foregroundColor(.white)
                    Text(difficulty.description)
                        .font(.caption)
                        .foregroundColor(.gray)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                Spacer()
                
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? .blue : .gray)
                    .font(.title3)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(red: 0.18, green: 0.18, blue: 0.20))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    OnboardingView()
}
