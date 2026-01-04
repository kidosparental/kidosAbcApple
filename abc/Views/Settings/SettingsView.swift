//
//  SettingsView.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \QuizModule.order) private var quizModules: [QuizModule]
    @Query private var exercises: [QuizExercise]
    @State private var showAddModule = false
    @State private var newModuleName = ""
    @State private var showGenerateAlert = false
    @State private var generationMessage = ""
    @State private var showLanguageSelection = false
    @State private var selectedLanguageCode: String?
    @State private var selectedExerciseType: ExerciseType = .keyboard
    @State private var showOnboarding = false
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    
    // Common language codes for speech synthesis
    let supportedLanguages: [(code: String, name: String)] = [
        ("en-US", "English (US)"),
        ("en-GB", "English (UK)"),
        ("es-ES", "Spanish (Spain)"),
        ("es-MX", "Spanish (Mexico)"),
        ("fr-FR", "French (France)"),
        ("de-DE", "German"),
        ("it-IT", "Italian"),
        ("pt-BR", "Portuguese (Brazil)"),
        ("pt-PT", "Portuguese (Portugal)"),
        ("ru-RU", "Russian"),
        ("ja-JP", "Japanese"),
        ("zh-CN", "Chinese (Simplified)"),
        ("zh-TW", "Chinese (Traditional)"),
        ("ko-KR", "Korean"),
        ("ar-SA", "Arabic"),
        ("hi-IN", "Hindi"),
        ("nl-NL", "Dutch"),
        ("pl-PL", "Polish"),
        ("sv-SE", "Swedish"),
        ("da-DK", "Danish"),
        ("no-NO", "Norwegian"),
        ("fi-FI", "Finnish")
    ]
    
    var body: some View {
        List {
            // MARK: - Content Generation
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Typing Curriculum")
                                .font(.headline)
                            Text("\(quizModules.count) modules, \(exercises.count) exercises")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            showLanguageSelection = true
                        } label: {
                            Label("Generate", systemImage: "wand.and.stars")
                                .font(.subheadline)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.blue)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    
                    Text("Generate complete typing curriculum with 20 modules and 200 exercises")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
            } header: {
                Text("Content")
            }
            
            // MARK: - Main Settings
            Section {
                NavigationLink {
                    AppleScreenTimeSettings()
                } label: {
                    Text("Parental Controls")
                }
                NavigationLink {
                    TutorSettings()
                } label: {
                    Text("Tutor Settings")
                }
                
                Button {
                    showOnboarding = true
                } label: {
                    HStack {
                        Text("Run Onboarding Again")
                        Spacer()
                        Image(systemName: "arrow.clockwise")
                            .foregroundStyle(.blue)
                    }
                }

            } header: {
                Text("Configuration")
            }
            Section {
                ForEach(quizModules) { module in
                    NavigationLink {
                        QuizModuleDetailView(module: module)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(module.title)
                                    .font(.body)
                                Spacer()
                                if module.totalAttempts > 0 {
                                    Text("\(module.successPercentage)%")
                                        .font(.caption)
                                        .fontWeight(.bold)
                                        .foregroundStyle(module.successRate >= 0.7 ? .green : module.successRate >= 0.5 ? .orange : .red)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(
                                            (module.successRate >= 0.7 ? Color.green : module.successRate >= 0.5 ? Color.orange : Color.red).opacity(0.2)
                                        )
                                        .clipShape(Capsule())
                                }
                            }
                            
                            HStack(spacing: 8) {
                                Text("\(module.exercises.count) exercises")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                
                                if module.totalAttempts > 0 {
                                    Text("•")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    
                                    HStack(spacing: 4) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.green)
                                        Text("\(module.totalCorrectAttempts)")
                                    }
                                    .font(.caption)
                                    
                                    HStack(spacing: 4) {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundStyle(.red)
                                        Text("\(module.totalIncorrectAttempts)")
                                    }
                                    .font(.caption)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                .onDelete(perform: deleteModules)
                .onMove(perform: moveModules)
                
                Button {
                    showAddModule = true
                } label: {
                    Label("Add Module", systemImage: "plus.circle.fill")
                }
            } header: {
                Text("Quiz Modules")
            }
        }
        .navigationTitle("Settings")
        .toolbar {
            EditButton()
        }
        .alert("Add Quiz Module", isPresented: $showAddModule) {
            TextField("Module Name", text: $newModuleName)
            Button("Cancel", role: .cancel) {
                newModuleName = ""
            }
            Button("Add") {
                addModule()
            }
        } message: {
            Text("Enter a name for the new quiz module")
        }
        .alert("Content Generated", isPresented: $showGenerateAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(generationMessage)
        }
        .sheet(isPresented: $showLanguageSelection) {
            NavigationStack {
                LanguageSelectionView(
                    supportedLanguages: supportedLanguages,
                    selectedLanguageCode: $selectedLanguageCode,
                    selectedExerciseType: $selectedExerciseType,
                    onGenerate: {
                        showLanguageSelection = false
                        generateSampleContent()
                    }
                )
            }
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView()
        }
    }
    
    private func addModule() {
        guard !newModuleName.isEmpty else { return }
        
        let newModule = QuizModule(title: newModuleName, order: quizModules.count)
        modelContext.insert(newModule)
        newModuleName = ""
    }
    
    private func deleteModules(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(quizModules[index])
        }
        reorderModules()
    }
    
    private func moveModules(from source: IndexSet, to destination: Int) {
        var updatedModules = quizModules
        updatedModules.move(fromOffsets: source, toOffset: destination)
        
        for (index, module) in updatedModules.enumerated() {
            module.order = index
        }
    }
    
    private func reorderModules() {
        for (index, module) in quizModules.enumerated() {
            module.order = index
        }
    }
    
    private func generateSampleContent() {

        // Get the language code, defaulting to English if none selected
        let languageCode = selectedLanguageCode ?? "en-US"
        
        // Get the curriculum for the selected language
        guard let curriculum = typingCurricula[languageCode] else {
            generationMessage = "No curriculum available for selected language."
            return
        }
        
        var addedModules = 0
        var addedExercises = 0
        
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
                // Check if exercise already exists in this module
                let exerciseExists = module.exercises.contains { 
                    $0.answer == wordItem.display 
                }
                
                if !exerciseExists {
                    let questionFormat: QuestionFormat = QuestionFormat(
                        showPicture: true,
                        showSpeaker: true,
                        exerciseTypeRaw: selectedExerciseType)
                    
                    let newExercise = QuizExercise(
                        questionAssetImg: wordItem.asset,  // Use asset for image filename
                        hint: "D O G",
                        answer: wordItem.display,  // Use display for the answer text
                        languageCode: selectedLanguageCode,
                        questionFomat: questionFormat,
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
                generationMessage = "Successfully added " + messages.joined(separator: " and ") + "!"
            } else {
                generationMessage = "All content already exists.\n\(quizModules.count) modules with \(exercises.count) exercises total."
            }
        } catch {
            generationMessage = "Error saving content: \(error.localizedDescription)"
        }
        
        showGenerateAlert = true
    }
}

// MARK: - Language Selection View (Multi-Step Wizard)
struct LanguageSelectionView: View {
    let supportedLanguages: [(code: String, name: String)]
    @Binding var selectedLanguageCode: String?
    @Binding var selectedExerciseType: ExerciseType
    let onGenerate: () -> Void
    @Environment(\.dismiss) private var dismiss
    
    @State private var currentStep = 1
    
    var body: some View {
        VStack(spacing: 0) {
            // Progress indicator
            HStack(spacing: 8) {
                ForEach(1...2, id: \.self) { step in
                    Circle()
                        .fill(step == currentStep ? Color.blue : Color.gray.opacity(0.3))
                        .frame(width: 10, height: 10)
                }
            }
            .padding(.top, 16)
            .padding(.bottom, 8)
            
            // Step content
            if currentStep == 1 {
                languageSelectionStep
            } else {
                exerciseTypeSelectionStep
            }
        }
        .navigationTitle(currentStep == 1 ? "Step 1: Language" : "Step 2: Exercise Type")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }
        }
    }
    
    // MARK: - Step 1: Language Selection
    private var languageSelectionStep: some View {
        VStack(spacing: 0) {
            List {

                Section {
                    ForEach(supportedLanguages, id: \.code) { language in
                        Button {
                            selectedLanguageCode = language.code
                            currentStep = 2
                        } label: {
                            HStack {
                                Text(language.name)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.secondary)
                                    .font(.caption)
                            }
                        }
                    }
                } header: {
                    Text("Supported Languages")
                } footer: {
                    Text("Choose a language for text-to-speech. The speaker button will appear in exercises and pronounce words in the selected language.")
                }
            }
        }
    }
    
    // MARK: - Step 2: Exercise Type Selection
    private var exerciseTypeSelectionStep: some View {
        VStack(spacing: 0) {
            List {
                Section {
                    // Show selected language
                    HStack {
                        Text("Language")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(selectedLanguageCode.flatMap { code in
                            supportedLanguages.first { $0.code == code }?.name
                        } ?? "No Audio")
                        .foregroundStyle(.primary)
                        Button {
                            currentStep = 1
                        } label: {
                            Text("Change")
                                .font(.caption)
                                .foregroundStyle(.blue)
                        }
                    }
                } header: {
                    Text("Selected Options")
                }
                
                Section {
                    Button {
                        selectedExerciseType = .keyboard
                        finishWizard()
                    } label: {
                        HStack(spacing: 16) {
                            Image(systemName: ExerciseType.keyboard.icon)
                                .font(.title2)
                                .foregroundStyle(.blue)
                                .frame(width: 40)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text(ExerciseType.keyboard.rawValue)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text("Type answers using the system keyboard")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            
                            Spacer()
                            
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                                .font(.caption)
                        }
                        .padding(.vertical, 8)
                    }
                    
                    Button {
                        selectedExerciseType = .dragAndDrop
                        finishWizard()
                    } label: {
                        HStack(spacing: 16) {
                            Image(systemName: ExerciseType.dragAndDrop.icon)
                                .font(.title2)
                                .foregroundStyle(.green)
                                .frame(width: 40)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text(ExerciseType.dragAndDrop.rawValue)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text("Drag and drop letters to spell words")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            
                            Spacer()
                            
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                                .font(.caption)
                        }
                        .padding(.vertical, 8)
                    }
                } header: {
                    Text("Exercise Type")
                } footer: {
                    Text("Choose how students will complete exercises. You can add both types by generating content multiple times.")
                }
            }
            
            // Back button at bottom
            Button {
                currentStep = 1
            } label: {
                HStack {
                    Image(systemName: "chevron.left")
                    Text("Back")
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.gray.opacity(0.1))
            }
            .buttonStyle(.plain)
        }
    }
    
    private func finishWizard() {
        // Call the generation with the selected type
        onGenerate()
    }
}


