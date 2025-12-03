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

            } header: {
                Text("Configuration")
            }
            Section {
                ForEach(quizModules) { module in
                    NavigationLink {
                        QuizModuleDetailView(module: module)
                    } label: {
                        HStack {
                            Text(module.title)
                            Spacer()
                            Text("\(module.exercises.count) exercises")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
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
                    onGenerate: {
                        showLanguageSelection = false
                        generateSampleContent()
                    }
                )
            }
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

        
        var addedModules = 0
        var addedExercises = 0
        
        for curriculum in typingCurriculum {
            // Check if module already exists
            let existingModule = quizModules.first { 
                $0.title == curriculum.title 
            }
            
            let module: QuizModule
            if let existing = existingModule {
                module = existing
            } else {
                // Create new module
                module = QuizModule(title: curriculum.title, order: curriculum.level - 1)
                modelContext.insert(module)
                addedModules += 1
            }
            
            // Add exercises to module
            for word in curriculum.words {
                // Check if exercise already exists in this module
                let exerciseExists = module.exercises.contains { 
                    $0.answer == word 
                }
                
                if !exerciseExists {
                    let newExercise = QuizExercise(
                        questionAssetImg: word,  // Use word as image asset name
                        answer: word,
                        languageCode: selectedLanguageCode,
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

// MARK: - Language Selection View
struct LanguageSelectionView: View {
    let supportedLanguages: [(code: String, name: String)]
    @Binding var selectedLanguageCode: String?
    let onGenerate: () -> Void
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        List {
            Section {
                Button {
                    selectedLanguageCode = nil
                    onGenerate()
                } label: {
                    HStack {
                        Text("No Audio")
                            .foregroundStyle(.primary)
                        Spacer()
                        if selectedLanguageCode == nil {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.blue)
                        }
                    }
                }
            } header: {
                Text("Audio Options")
            } footer: {
                Text("Select 'No Audio' if you don't want speech support for these exercises.")
            }
            
            Section {
                ForEach(supportedLanguages, id: \.code) { language in
                    Button {
                        selectedLanguageCode = language.code
                        onGenerate()
                    } label: {
                        HStack {
                            Text(language.name)
                                .foregroundStyle(.primary)
                            Spacer()
                            if selectedLanguageCode == language.code {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.blue)
                            }
                        }
                    }
                }
            } header: {
                Text("Supported Languages")
            } footer: {
                Text("Choose a language for text-to-speech. The speaker button will appear in exercises and pronounce words in the selected language.")
            }
        }
        .navigationTitle("Select Language")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }
        }
    }
}

