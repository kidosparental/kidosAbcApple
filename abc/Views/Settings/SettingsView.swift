//
//  SettingsView.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import SwiftUI
import SwiftData

enum ModuleGroup: Hashable {
    case difficulty(PlayDifficulty)
    case mixed

    var title: String {
        switch self {
        case .difficulty(let d): return d.title
        case .mixed: return "Mixed Practice"
        }
    }

    var icon: String {
        switch self {
        case .difficulty(let d): return d.icon
        case .mixed: return "rectangle.3.group.fill"
        }
    }
}

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \QuizModule.order) private var quizModules: [QuizModule]
    @Query private var exercises: [QuizExercise]
    @State private var showAddModule = false
    @State private var newModuleName = ""
    @State private var showGenerateAlert = false
    @State private var generationMessage = ""
    @State private var selectedLanguageCode: String?
    @State private var selectedExerciseType: ExerciseType = .keyboard
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("gameDifficulty") private var gameDifficulty: String = PlayDifficulty.all.rawValue
    @AppStorage("hardModeUsesDrag") private var hardModeUsesDrag: Bool = false
    @AppStorage("pointsPerCorrectAnswer") private var pointsPerCorrectAnswer: Int = 50
    @FocusState private var pointsFieldFocused: Bool

    private var modulesByGroup: [(ModuleGroup, [QuizModule])] {
        let groups = Dictionary(grouping: quizModules) { module -> ModuleGroup in
            module.isMixed ? .mixed : .difficulty(module.derivedDifficulty)
        }
        let order: [ModuleGroup] = [
            .difficulty(.easy),
            .difficulty(.medium),
            .difficulty(.hard),
            .mixed
        ]
        return order.compactMap { group in
            guard let modules = groups[group], !modules.isEmpty else { return nil }
            return (group, modules.sorted { $0.order < $1.order })
        }
    }
    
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
            
            // MARK: - Main Settings
            Section {
                NavigationLink {
                    AppleScreenTimeSettings()
                } label: {
                    Text("Screen Time Controls")
                }
                .simultaneousGesture(TapGesture().onEnded { dismissKeyboard() })

                pointsPerCorrectAnswerRow

                NavigationLink {
                    GeneralSettings()
                } label: {
                    Text("General")
                }
                .simultaneousGesture(TapGesture().onEnded { dismissKeyboard() })

            } header: {
                Text("Configuration")
            }

            Section {
                Picker(selection: $gameDifficulty) {
                    ForEach(PlayDifficulty.allCases) { difficulty in
                        Label(difficulty.title, systemImage: difficulty.icon)
                            .tag(difficulty.rawValue)
                    }
                } label: {
                    Text("Game Difficulty")
                }

                Toggle(isOn: $hardModeUsesDrag) {
                    HStack(spacing: 12) {
                        Image(systemName: hardModeUsesDrag ? ExerciseType.dragAndDrop.icon : ExerciseType.keyboard.icon)
                            .foregroundStyle(.orange)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(hardModeUsesDrag ? "Hard Mode: Drag & Drop" : "Hard Mode: Keyboard Typing")
                            Text(hardModeUsesDrag ? "Drag letters into place" : "Type with the keyboard")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Game Type")
            } footer: {
                Text("Easy = listen & pick a letter. Medium = pick the matching picture. Hard = spell the word. Use the toggle to switch between dragging or typing in Hard mode.")
            }

            ForEach(modulesByGroup, id: \.0) { group, modules in
                Section {
                    ForEach(modules) { module in
                        NavigationLink {
                            QuizModuleDetailView(module: module)
                        } label: {
                            moduleRow(module)
                        }
                        .simultaneousGesture(TapGesture().onEnded { dismissKeyboard() })
                    }
                    .onDelete { offsets in
                        deleteModules(in: modules, at: offsets)
                    }
                } header: {
                    Label(group.title, systemImage: group.icon)
                }
            }

            Section {
                Button {
                    showAddModule = true
                } label: {
                    Label("Add Module", systemImage: "plus.circle.fill")
                }
            }
        }
        .navigationTitle("Settings")
        .toolbar {
            EditButton()
        }
        .background(ViewLifecycleObserver(onWillDisappear: { dismissKeyboard() }))
        .onDisappear { dismissKeyboard() }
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
    }
    
    private func dismissKeyboard() {
        pointsFieldFocused = false
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil, from: nil, for: nil
        )
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .forEach { $0.endEditing(true) }
    }

    private var pointsPerCorrectAnswerRow: some View {
        HStack {
            Text("Points per correct answer:")
            Spacer()
            TextField("", value: $pointsPerCorrectAnswer, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .focused($pointsFieldFocused)
                .fixedSize()
                .foregroundStyle(.secondary)
                .toolbar {
                    if pointsFieldFocused {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button {
                                pointsFieldFocused = false
                            } label: {
                                Text("Done").fontWeight(.semibold)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.blue)
                        }
                    }
                }
                .onChange(of: pointsFieldFocused) { _, isFocused in
                    if isFocused {
                        DispatchQueue.main.async {
                            UIApplication.shared.sendAction(
                                #selector(UIResponder.selectAll(_:)),
                                to: nil, from: nil, for: nil
                            )
                        }
                    }
                }
                .onChange(of: pointsPerCorrectAnswer) { _, newValue in
                    let clamped = min(max(newValue, 0), 1000)
                    if clamped != newValue { pointsPerCorrectAnswer = clamped }
                }
            Stepper("", value: $pointsPerCorrectAnswer, in: 0...1000)
                .labelsHidden()
        }
    }

    @ViewBuilder
    private func moduleRow(_ module: QuizModule) -> some View {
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

    private func addModule() {
        guard !newModuleName.isEmpty else { return }

        let newModule = QuizModule(title: newModuleName, order: quizModules.count)
        modelContext.insert(newModule)
        newModuleName = ""
    }

    private func deleteModules(in group: [QuizModule], at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(group[index])
        }
        reorderModules()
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

// MARK: - View Lifecycle Observer
/// Reports `viewWillDisappear` from UIKit. Fires earlier than SwiftUI's
/// `.onDisappear` — before the navigation transition begins — so it can
/// dismiss the keyboard before a child view is pushed.
struct ViewLifecycleObserver: UIViewControllerRepresentable {
    let onWillDisappear: () -> Void

    func makeUIViewController(context: Context) -> Controller {
        let vc = Controller()
        vc.onWillDisappear = onWillDisappear
        return vc
    }

    func updateUIViewController(_ uiViewController: Controller, context: Context) {
        uiViewController.onWillDisappear = onWillDisappear
    }

    final class Controller: UIViewController {
        var onWillDisappear: (() -> Void)?

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            onWillDisappear?()
        }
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


