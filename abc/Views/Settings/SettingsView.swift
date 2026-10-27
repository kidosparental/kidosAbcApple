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
    case custom

    var title: String {
        switch self {
        case .difficulty(let d): return d.title
        case .mixed: return "Mixed Practice"
        case .custom: return "Custom Modules"
        }
    }

    var icon: String {
        switch self {
        case .difficulty(let d): return d.icon
        case .mixed: return "rectangle.3.group.fill"
        case .custom: return "wand.and.stars"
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
    @State private var groupPendingClear: ModuleGroup? = nil
    @State private var showResetChildLevel = false
    @AppStorage("childLevelHighWaterMark") private var childLevelHighWaterMark = 0
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("gameDifficulty") private var gameDifficulty: String = PlayDifficulty.auto.rawValue
    @AppStorage("spellingInput") private var spellingInputRaw: String = SpellingInput.migratedDefault

    private var spellingInput: SpellingInput {
        SpellingInput(rawValue: spellingInputRaw) ?? .keyboard
    }
    @AppStorage("pointsPerCorrectAnswer") private var pointsPerCorrectAnswer: Int = 50
    @AppStorage("selectedLanguageForGuessing") private var selectedLanguageForGuessing: String = "en-US"
    @FocusState private var pointsFieldFocused: Bool

    private var modulesByGroup: [(ModuleGroup, [QuizModule])] {
        // Unapproved AI sets live in the "Waiting for Review" section until
        // approved — listing them here too would be confusing.
        let visibleModules = quizModules.filter { $0.isApproved }
        let groups = Dictionary(grouping: visibleModules) { module -> ModuleGroup in
            if module.isCustom { return .custom }
            return module.isMixed ? .mixed : .difficulty(module.derivedDifficulty)
        }
        let order: [ModuleGroup] = [
            .difficulty(.easy),
            .difficulty(.medium),
            .difficulty(.hard),
            .mixed,
            .custom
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

                VStack(alignment: .leading, spacing: 4) {
                    Picker(selection: $spellingInputRaw) {
                        ForEach(SpellingInput.allCases) { input in
                            Label(input.title, systemImage: input.icon)
                                .tag(input.rawValue)
                        }
                    } label: {
                        Text("Spelling Input")
                    }

                    Text(spellingInput.caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // The ratchet never lowers on its own, so a hand-me-down
                // device needs this explicit way back to beginner words.
                if childLevelHighWaterMark > 0 {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Child's Level")
                            Text("Longest word spelled cleanly: \(childLevelHighWaterMark) letters")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            showResetChildLevel = true
                        } label: {
                            Text("Reset")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.borderless)
                    }
                }
            } header: {
                Text("Game Type")
            } footer: {
                Text("Auto picks the right exercise for your child and brings back tricky words. Easy = listen & pick a letter. Medium = pick the matching picture. Hard = spell the word with the chosen input — drag & drop (easier), keyboard (harder), or a mix of both.")
            }

            // On-device AI word-set generation. Renders nothing on devices
            // without Apple Intelligence.
            if #available(iOS 26.0, *) {
                AIWordSetsSection()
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
                    HStack {
                        Label(group.title, systemImage: group.icon)
                        Spacer()
                        Button {
                            groupPendingClear = group
                        } label: {
                            Text("Clear")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.borderless)
                        .textCase(nil)
                    }
                }
            }

            Section {
                Button {
                    showAddModule = true
                } label: {
                    Label("Add Module", systemImage: "plus.circle.fill")
                }

                Button {
                    generateDefaultModules(for: .easy)
                } label: {
                    Label("Add Default Easy Modules", systemImage: PlayDifficulty.easy.icon)
                }

                Button {
                    generateDefaultModules(for: .medium)
                } label: {
                    Label("Add Default Medium Modules", systemImage: PlayDifficulty.medium.icon)
                }

                Button {
                    generateDefaultModules(for: .hard)
                } label: {
                    Label("Add Default Hard Modules", systemImage: PlayDifficulty.hard.icon)
                }
            } footer: {
                Text("Re-add the built-in curriculum for the current language. Modules and exercises that already exist are kept.")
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
        .alert(
            "Clear all modules in this group?",
            isPresented: Binding(
                get: { groupPendingClear != nil },
                set: { if !$0 { groupPendingClear = nil } }
            ),
            presenting: groupPendingClear
        ) { group in
            Button("Clear", role: .destructive) {
                clearGroup(group)
            }
            Button("Cancel", role: .cancel) { }
        } message: { group in
            Text("This removes every module listed under \(group.title), including custom ones. You can re-add the defaults afterwards.")
        }
        .alert("Reset child's level?", isPresented: $showResetChildLevel) {
            Button("Reset", role: .destructive) {
                childLevelHighWaterMark = 0
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Auto difficulty and AI word sets will start from short words again and work back up. Use this when a younger child takes over.")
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
                if module.generatedByAI {
                    Image(systemName: "sparkles")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if !module.includeInLessons {
                    Image(systemName: "pause.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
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
        let trimmedName = newModuleName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        let newModule = QuizModule(title: trimmedName, order: quizModules.count, isCustom: true)
        modelContext.insert(newModule)
        newModuleName = ""
    }

    private func deleteModules(in group: [QuizModule], at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(group[index])
        }
        reorderModules()
    }

    /// Deletes every module that lives under the given header group (Easy /
    /// Medium / Hard / Mixed) — covers defaults *and* anything custom the
    /// user added under that difficulty. Cascade delete on `exercises`
    /// removes their exercises too.
    private func clearGroup(_ group: ModuleGroup) {
        let toDelete = quizModules.filter { module in
            let moduleGroup: ModuleGroup
            if module.isCustom {
                moduleGroup = .custom
            } else {
                moduleGroup = module.isMixed ? .mixed : .difficulty(module.derivedDifficulty)
            }
            return moduleGroup == group
        }
        for module in toDelete {
            modelContext.delete(module)
        }
        reorderModules()
    }
    
    private func reorderModules() {
        for (index, module) in quizModules.enumerated() {
            module.order = index
        }
    }
    
    /// Adds the default curriculum modules for the given difficulty in the
    /// user's currently-selected language. Existing modules with the same
    /// title are reused; existing exercises with the same answer are skipped.
    /// Hard exercises are stored as `.keyboard` — the runtime picks between
    /// keyboard and drag-and-drop based on the Spelling Input setting, so
    /// only one stored variant is needed.
    private func generateDefaultModules(for difficulty: PlayDifficulty) {
        guard let curriculum = typingCurricula[selectedLanguageForGuessing] else {
            generationMessage = "No default curriculum is available for the current language."
            showGenerateAlert = true
            return
        }

        let titleSuffix: String
        switch difficulty {
        case .easy: titleSuffix = " — Easy"
        case .medium: titleSuffix = " — Medium"
        case .hard: titleSuffix = " — Hard"
        case .all, .auto: titleSuffix = ""
        }

        let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map { String($0) }
        let allAssets = Array(Set(curriculum.flatMap { $0.words.map { $0.asset } }))

        var addedModules = 0
        var addedExercises = 0

        for level in curriculum {
            let title = level.title + titleSuffix
            let module: QuizModule
            if let existing = quizModules.first(where: { $0.title == title }) {
                module = existing
                if module.difficulty == nil {
                    module.difficulty = difficulty.rawValue
                }
            } else {
                module = QuizModule(
                    title: title,
                    order: quizModules.count + addedModules,
                    difficulty: difficulty.rawValue
                )
                modelContext.insert(module)
                addedModules += 1
            }

            switch difficulty {
            case .easy:
                // Random letter audio → letter multiple-choice
                for _ in 0..<level.words.count {
                    let target = alphabet.randomElement() ?? "A"
                    let distractors = alphabet.filter { $0 != target }.shuffled().prefix(3)
                    let options = (Array(distractors) + [target]).shuffled()
                    let exercise = QuizExercise(
                        questionAssetImg: nil,
                        hint: nil,
                        answer: target,
                        languageCode: selectedLanguageForGuessing,
                        options: options,
                        questionFomat: QuestionFormat(
                            showPicture: false,
                            showSpeaker: true,
                            exerciseTypeRaw: .audioToLetter
                        ),
                        module: module
                    )
                    modelContext.insert(exercise)
                    addedExercises += 1
                }

            case .medium:
                // Word text → picture multiple-choice
                for wordItem in level.words {
                    let exists = module.exercises.contains {
                        $0.answer == wordItem.display
                            && $0.questionFormat.exerciseTypeRaw == .wordToPicture
                    }
                    if exists { continue }
                    let distractors = allAssets.filter { $0 != wordItem.asset }.shuffled().prefix(3)
                    let options = (Array(distractors) + [wordItem.asset]).shuffled()
                    let exercise = QuizExercise(
                        questionAssetImg: wordItem.asset,
                        hint: nil,
                        answer: wordItem.display,
                        languageCode: selectedLanguageForGuessing,
                        options: options,
                        questionFomat: QuestionFormat(
                            showPicture: false,
                            showSpeaker: false,
                            exerciseTypeRaw: .wordToPicture
                        ),
                        module: module
                    )
                    modelContext.insert(exercise)
                    addedExercises += 1
                }

            case .hard:
                // Spell-the-word. Stored as .keyboard; the activity stage
                // renders it per the Spelling Input setting at play time.
                for wordItem in level.words {
                    let exists = module.exercises.contains {
                        $0.answer == wordItem.display
                            && PlayDifficulty.hard.includes($0.questionFormat.exerciseTypeRaw)
                    }
                    if exists { continue }
                    let exercise = QuizExercise(
                        questionAssetImg: wordItem.asset,
                        hint: wordItem.display.uppercased().map { String($0) }.joined(separator: " "),
                        answer: wordItem.display,
                        languageCode: selectedLanguageForGuessing,
                        questionFomat: QuestionFormat(
                            showPicture: true,
                            showSpeaker: true,
                            exerciseTypeRaw: .keyboard
                        ),
                        module: module
                    )
                    modelContext.insert(exercise)
                    addedExercises += 1
                }

            case .all, .auto:
                break
            }
        }

        do {
            try modelContext.save()
            var parts: [String] = []
            if addedModules > 0 { parts.append("\(addedModules) module(s)") }
            if addedExercises > 0 { parts.append("\(addedExercises) exercise(s)") }
            if parts.isEmpty {
                generationMessage = "All default \(difficulty.title.lowercased()) content already exists."
            } else {
                generationMessage = "Added " + parts.joined(separator: " and ") + "."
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


