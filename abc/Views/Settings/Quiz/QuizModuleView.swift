//
//  QuizModuleView.swift
//  abc
//
//  Created by Ansis Atteka on 12/2/25.
//

import SwiftUI
import SwiftData
import PhotosUI

// MARK: - Quiz Module Detail View
struct QuizModuleDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var module: QuizModule
    @State private var showAddExercise = false
    @State private var showQuickAdd = false
    @State private var exerciseToEdit: QuizExercise?
    @State private var practiceThisSet = false
    @State private var lessonExercise: QuizExercise?

    var body: some View {
        List {
            Section {
                Button {
                    practiceThisSet = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "play.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.green)
                        Text("Practice this set")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
                .disabled(module.exercises.isEmpty)
            }

            Section {
                TextField("Module Title", text: $module.title)
                Toggle("Include in Lessons", isOn: $module.includeInLessons)
            } header: {
                Text("Module Info")
            } footer: {
                Text("When off, this module is kept here and playable with Practice this set, but the main game won't serve its words.")
            }
            
            // Statistics Section
            if module.totalAttempts > 0 {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Success Rate")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("\(module.successPercentage)%")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundStyle(.green)
                        }
                        
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("Total Attempts")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("\(module.totalAttempts)")
                                .font(.title2)
                                .fontWeight(.bold)
                        }
                    }
                    .padding(.vertical, 4)
                    
                    HStack {
                        Label("\(module.totalCorrectAttempts)", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        
                        Spacer()
                        
                        Label("\(module.totalIncorrectAttempts)", systemImage: "xmark.circle.fill")
                            .foregroundStyle(.red)
                    }
                    .font(.subheadline)
                    
                    HStack {
                        Text("Exercises Attempted")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(module.exercisesWithAttempts) / \(module.exercises.count)")
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                } header: {
                    Text("Statistics")
                }
            }
            
            Section {
                ForEach(module.exercises) { exercise in
                    Button {
                        exerciseToEdit = exercise
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label(exercise.questionFormat.exerciseTypeRaw.rawValue, systemImage: exercise.questionFormat.exerciseTypeRaw.icon)
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(.blue.opacity(0.2))
                                    .clipShape(Capsule())
                                Spacer()
                                Image(systemName: "square.and.pencil")
                                    .foregroundStyle(.secondary)
                            }
                            
                            if let questionAsset = exercise.questionAssetImg {
                                // Try to display the image
                                if let image = loadImage(from: questionAsset) {
                                    image
                                        .resizable()
                                        .scaledToFit()
                                        .frame(maxHeight: 150)
                                        .cornerRadius(8)
                                } else {
                                    Label(questionAsset, systemImage: "photo")
                                        .font(.subheadline)
                                }
                            } else {
                                Text("No question image")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            
                            if let answer = exercise.answer {
                                Text("Answer: \(answer)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            
                            // Statistics
                            if exercise.totalAttempts > 0 {
                                HStack(spacing: 12) {
                                    Label("\(exercise.correctAttempts)", systemImage: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                        .font(.caption)

                                    Label("\(exercise.incorrectAttempts)", systemImage: "xmark.circle.fill")
                                        .foregroundStyle(.red)
                                        .font(.caption)

                                    Spacer()

                                    Text("\(exercise.successPercentage)%")
                                        .font(.caption)
                                        .fontWeight(.bold)
                                        .foregroundStyle(exercise.successRate >= 0.7 ? .green : exercise.successRate >= 0.5 ? .orange : .red)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(
                                            (exercise.successRate >= 0.7 ? Color.green : exercise.successRate >= 0.5 ? Color.orange : Color.red).opacity(0.2)
                                        )
                                        .clipShape(Capsule())
                                }
                            }

                            // Struggling spelling words get a guided
                            // mini-lesson a parent can start on demand.
                            if canPlayLesson(exercise) {
                                Button {
                                    lessonExercise = exercise
                                } label: {
                                    Label("Play lesson", systemImage: "graduationcap.fill")
                                        .font(.caption.weight(.semibold))
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .tint(.purple)
                            }
                        }
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // Make the whole row tappable — a plain button in a List
                        // only hit-tests opaque content without this.
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .onDelete(perform: deleteExercises)
                
                Button {
                    showAddExercise = true
                } label: {
                    Label("Add Exercise", systemImage: "plus.circle.fill")
                }

                Button {
                    showQuickAdd = true
                } label: {
                    Label("Quick Add Words", systemImage: "text.badge.plus")
                }
            } header: {
                Text("Exercises")
            }
        }
        .navigationTitle(module.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            EditButton()
        }
        .sheet(isPresented: $showAddExercise) {
            AddExerciseView(module: module)
        }
        .sheet(isPresented: $showQuickAdd) {
            QuickAddWordsView(module: module)
        }
        .sheet(item: $exerciseToEdit) { exercise in
            EditExerciseView(exercise: exercise)
        }
        .fullScreenCover(isPresented: $practiceThisSet) {
            MainView(restrictedModule: module) {
                practiceThisSet = false
            }
        }
        .fullScreenCover(item: $lessonExercise) { exercise in
            MiniLessonView(exercise: exercise) {
                lessonExercise = nil
            }
        }
    }

    /// Lessons exist for spelling words the child is stuck on: teaching has
    /// fired for the word, or it succeeds less than half the time.
    private func canPlayLesson(_ exercise: QuizExercise) -> Bool {
        let type = exercise.questionFormat.exerciseTypeRaw
        guard type == .keyboard || type == .dragAndDrop,
              let answer = exercise.answer, answer.count > 1 else { return false }
        return exercise.teachingCount > 0
            || (exercise.totalAttempts > 0 && exercise.successRate < 0.5)
    }

    private func deleteExercises(at offsets: IndexSet) {
        for index in offsets {
            let exercise = module.exercises[index]
            modelContext.delete(exercise)
        }
    }
    
    private func loadImage(from path: String) -> Image? {
        // First, try to load from asset catalog
        if UIImage(named: path) != nil {
            return Image(path)
        }
        
        // Then, try to load from documents directory
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsPath.appendingPathComponent(path)
        
        if let uiImage = UIImage(contentsOfFile: fileURL.path) {
            return Image(uiImage: uiImage)
        }
        
        return nil
    }
}

// MARK: - Add Exercise View
struct AddExerciseView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let module: QuizModule

    @AppStorage("selectedLanguageForGuessing") private var selectedLanguageForGuessing: String = "en-US"
    @State private var answer = ""
    @State private var exerciseType: ExerciseType = .keyboard
    @State private var imageSource: ImageSource = .asset
    @State private var assetName = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showAssetPicker = false
    @State private var capturedImage: UIImage?
    @State private var selectedLibraryImage: UIImage?

    enum ImageSource {
        case asset, camera, library
    }

    /// Listen & Pick has no picture; every other type shows one.
    private var needsImage: Bool { exerciseType != .audioToLetter }

    /// Word to Picture answers must be bundled assets — the picture grid at
    /// play time renders options via `Image(asset)`, which can't load photos
    /// saved to Documents.
    private var allowsPhotoSources: Bool {
        exerciseType == .keyboard || exerciseType == .dragAndDrop
    }

    private var trimmedAnswer: String {
        answer.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedAssetName: String {
        assetName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ExerciseTypeGrid(selection: $exerciseType)
                } header: {
                    Text("Type")
                }

                if needsImage {
                    if allowsPhotoSources {
                        Section {
                            Picker("Image Source", selection: $imageSource) {
                                Label("Photo Library", systemImage: "photo.on.rectangle")
                                    .tag(ImageSource.library)
                                Label("Camera", systemImage: "camera")
                                    .tag(ImageSource.camera)
                                Label("App Pictures", systemImage: "photo.stack")
                                    .tag(ImageSource.asset)
                            }
                            .pickerStyle(.segmented)
                        } header: {
                            Text("Question Image")
                        }

                        Section {
                            switch imageSource {
                            case .asset:
                                assetSourceView
                            case .camera:
                                cameraSourceView
                            case .library:
                                librarySourceView
                            }
                        }
                    } else {
                        Section {
                            assetSourceView
                        } header: {
                            Text("Answer Picture")
                        } footer: {
                            Text("The picture is the correct answer — three distractor pictures are added automatically.")
                        }
                    }
                }

                Section {
                    if exerciseType == .audioToLetter {
                        TextField("Letter", text: $answer)
                            .textInputAutocapitalization(.characters)
                            .submitLabel(.done)
                            .onSubmit {
                                if canAddExercise { addExercise() }
                            }
                    } else {
                        TextField(exerciseType == .wordToPicture ? "Word shown to the child" : "Answer", text: $answer)
                            .submitLabel(.done)
                            .onSubmit {
                                if canAddExercise { addExercise() }
                            }
                    }
                } header: {
                    Text("Answer")
                } footer: {
                    if exerciseType == .audioToLetter {
                        Text("One letter. The app speaks it and builds four letter choices automatically.")
                    }
                }
            }
            .navigationTitle("Add Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: exerciseType) { _, _ in
                // Photo sources only make sense for spelling exercises.
                if !allowsPhotoSources {
                    imageSource = .asset
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        addExercise()
                    }
                    .disabled(!canAddExercise)
                }
            }
            .sheet(isPresented: $showCamera) {
                ImagePicker(sourceType: .camera, selectedImage: $capturedImage)
            }
            .sheet(isPresented: $showAssetPicker) {
                BundledAssetPickerView(selectedAsset: $assetName)
            }
        }
    }
    
    @ViewBuilder
    private var assetSourceView: some View {
        TextField("App Picture Name", text: $assetName)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .submitLabel(.done)
            .onSubmit {
                if canAddExercise { addExercise() }
            }

        Button {
            showAssetPicker = true
        } label: {
            Label("Browse App Pictures…", systemImage: "photo.stack")
        }

        AssetImagePreview(assetName: assetName)
    }

    @ViewBuilder
    private var cameraSourceView: some View {
        if let image = capturedImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 200)
                .cornerRadius(8)
            
            Button("Retake Photo") {
                showCamera = true
            }
        } else {
            Button {
                showCamera = true
            } label: {
                Label("Take Photo", systemImage: "camera")
            }
        }
    }
    
    @ViewBuilder
    private var librarySourceView: some View {
        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
            Label("Select Photo", systemImage: "photo.on.rectangle")
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    selectedLibraryImage = image
                }
            }
        }
        
        if let image = selectedLibraryImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 200)
                .cornerRadius(8)
        }
    }
    
    private var canAddExercise: Bool {
        switch exerciseType {
        case .audioToLetter:
            // Exactly one letter — the app builds the choices from it.
            return trimmedAnswer.count == 1 && trimmedAnswer.first!.isLetter
        case .wordToPicture:
            // The picture IS the answer, so it must resolve to a bundled asset.
            return !trimmedAnswer.isEmpty && UIImage(named: trimmedAssetName) != nil
        case .keyboard, .dragAndDrop:
            guard !trimmedAnswer.isEmpty else { return false }
            switch imageSource {
            case .asset:
                return !trimmedAssetName.isEmpty
            case .camera:
                return capturedImage != nil
            case .library:
                return selectedLibraryImage != nil
            }
        }
    }

    private func addExercise() {
        let imagePath: String?
        var options: [String]? = nil
        var finalAnswer = trimmedAnswer

        switch exerciseType {
        case .audioToLetter:
            imagePath = nil
            finalAnswer = finalAnswer.uppercased()
            options = CustomExerciseBuilder.letterOptions(for: finalAnswer)

        case .wordToPicture:
            imagePath = trimmedAssetName
            options = CustomExerciseBuilder.pictureOptions(for: trimmedAssetName)

        case .keyboard, .dragAndDrop:
            switch imageSource {
            case .asset:
                imagePath = trimmedAssetName
            case .camera:
                imagePath = saveImageToDocuments(capturedImage, prefix: "camera")
            case .library:
                imagePath = saveImageToDocuments(selectedLibraryImage, prefix: "library")
            }
        }

        let exercise = QuizExercise(
            questionAssetImg: imagePath,
            hint: CustomExerciseBuilder.derivedHint(for: exerciseType, answer: finalAnswer),
            answer: finalAnswer,
            languageCode: selectedLanguageForGuessing,
            options: options,
            questionFomat: CustomExerciseBuilder.questionFormat(for: exerciseType),
            module: module
        )

        modelContext.insert(exercise)
        module.exercises.append(exercise)

        dismiss()
    }
    
    private func saveImageToDocuments(_ image: UIImage?, prefix: String) -> String? {
        guard let image = image,
              let data = image.jpegData(compressionQuality: 0.8) else {
            return nil
        }
        
        let filename = "\(prefix)_\(UUID().uuidString).jpg"
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsPath.appendingPathComponent(filename)
        
        do {
            try data.write(to: fileURL)
            return filename
        } catch {
            print("Error saving image: \(error)")
            return nil
        }
    }
}

// MARK: - Edit Exercise View
struct EditExerciseView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Bindable var exercise: QuizExercise

    @AppStorage("selectedLanguageForGuessing") private var selectedLanguageForGuessing: String = "en-US"
    @State private var answer: String
    @State private var exerciseType: ExerciseType
    @State private var imageSource: ImageSource = .asset
    @State private var assetName: String
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showAssetPicker = false
    @State private var capturedImage: UIImage?
    @State private var selectedLibraryImage: UIImage?
    @State private var hasChangedImage = false

    enum ImageSource {
        case asset, camera, library
    }

    init(exercise: QuizExercise) {
        self.exercise = exercise
        _answer = State(initialValue: exercise.answer ?? "")
        _exerciseType = State(initialValue: exercise.questionFormat.exerciseTypeRaw)
        _assetName = State(initialValue: exercise.questionAssetImg ?? "")
    }

    /// Listen & Pick has no picture; every other type shows one.
    private var needsImage: Bool { exerciseType != .audioToLetter }

    /// Word to Picture answers must be bundled assets — the picture grid at
    /// play time renders options via `Image(asset)`, which can't load photos
    /// saved to Documents.
    private var allowsPhotoSources: Bool {
        exerciseType == .keyboard || exerciseType == .dragAndDrop
    }

    private var trimmedAnswer: String {
        answer.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedAssetName: String {
        assetName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        switch exerciseType {
        case .audioToLetter:
            return trimmedAnswer.count == 1 && trimmedAnswer.first!.isLetter
        case .wordToPicture:
            guard !trimmedAnswer.isEmpty else { return false }
            if hasChangedImage {
                return UIImage(named: trimmedAssetName) != nil
            }
            // Keeping the existing image: it must be a bundled asset.
            return UIImage(named: exercise.questionAssetImg ?? "") != nil
        case .keyboard, .dragAndDrop:
            guard !trimmedAnswer.isEmpty else { return false }
            if hasChangedImage {
                switch imageSource {
                case .asset:
                    return !trimmedAssetName.isEmpty
                case .camera:
                    return capturedImage != nil
                case .library:
                    return selectedLibraryImage != nil
                }
            }
            return exercise.questionAssetImg != nil
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ExerciseTypeGrid(selection: $exerciseType)
                } header: {
                    Text("Type")
                }

                if needsImage {
                    if allowsPhotoSources {
                        Section {
                            Picker("Image Source", selection: $imageSource) {
                                Label("Photo Library", systemImage: "photo.on.rectangle")
                                    .tag(ImageSource.library)
                                Label("Camera", systemImage: "camera")
                                    .tag(ImageSource.camera)
                                Label("App Pictures", systemImage: "photo.stack")
                                    .tag(ImageSource.asset)
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: imageSource) { _, _ in
                                hasChangedImage = true
                            }
                        } header: {
                            Text("Question Image")
                        }
                    }

                    Section {
                        // Show current image if not changed
                        if !hasChangedImage, let currentImagePath = exercise.questionAssetImg {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Current Image")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)

                                if let image = loadImage(from: currentImagePath) {
                                    image
                                        .resizable()
                                        .scaledToFit()
                                        .frame(maxHeight: 200)
                                        .cornerRadius(8)
                                } else {
                                    Label(currentImagePath, systemImage: "photo")
                                        .font(.subheadline)
                                }
                            }
                        }

                        switch imageSource {
                        case .asset:
                            assetSourceView
                        case .camera:
                            cameraSourceView
                        case .library:
                            librarySourceView
                        }
                    } header: {
                        if !allowsPhotoSources {
                            Text("Answer Picture")
                        }
                    } footer: {
                        if !allowsPhotoSources {
                            Text("The picture is the correct answer — three distractor pictures are added automatically.")
                        }
                    }
                }

                Section {
                    if exerciseType == .audioToLetter {
                        TextField("Letter", text: $answer)
                            .textInputAutocapitalization(.characters)
                            .submitLabel(.done)
                            .onSubmit {
                                saveChanges()
                            }
                    } else {
                        TextField(exerciseType == .wordToPicture ? "Word shown to the child" : "Answer", text: $answer)
                            .submitLabel(.done)
                            .onSubmit {
                                saveChanges()
                            }
                    }
                } header: {
                    Text("Answer")
                } footer: {
                    if exerciseType == .audioToLetter {
                        Text("One letter. The app speaks it and builds four letter choices automatically.")
                    }
                }
            }
            .navigationTitle("Edit Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: exerciseType) { _, _ in
                // Photo sources only make sense for spelling exercises.
                if !allowsPhotoSources && imageSource != .asset {
                    imageSource = .asset
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveChanges()
                    }
                    .disabled(!canSave)
                }
            }
            .sheet(isPresented: $showCamera) {
                ImagePicker(sourceType: .camera, selectedImage: $capturedImage)
            }
            .sheet(isPresented: $showAssetPicker) {
                BundledAssetPickerView(selectedAsset: $assetName)
            }
        }
    }

    @ViewBuilder
    private var assetSourceView: some View {
        TextField("App Picture Name", text: $assetName)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .submitLabel(.done)
            .onSubmit {
                saveChanges()
            }
            .onChange(of: assetName) { _, _ in
                hasChangedImage = true
            }

        Button {
            showAssetPicker = true
        } label: {
            Label("Browse App Pictures…", systemImage: "photo.stack")
        }

        AssetImagePreview(assetName: assetName)
    }
    
    @ViewBuilder
    private var cameraSourceView: some View {
        if let image = capturedImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 200)
                .cornerRadius(8)
            
            Button("Retake Photo") {
                showCamera = true
            }
        } else {
            Button {
                showCamera = true
            } label: {
                Label("Take Photo", systemImage: "camera")
            }
        }
    }
    
    @ViewBuilder
    private var librarySourceView: some View {
        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
            Label("Select Photo", systemImage: "photo.on.rectangle")
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            hasChangedImage = true
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    selectedLibraryImage = image
                }
            }
        }
        
        if let image = selectedLibraryImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 200)
                .cornerRadius(8)
        }
    }
    
    private func saveChanges() {
        guard canSave else { return }

        let typeChanged = exerciseType != exercise.questionFormat.exerciseTypeRaw
        var finalAnswer = trimmedAnswer
        if exerciseType == .audioToLetter {
            finalAnswer = finalAnswer.uppercased()
        }
        let answerChanged = finalAnswer != (exercise.answer ?? "")

        exercise.answer = finalAnswer
        // Replace the whole format so showPicture/showSpeaker track the type.
        exercise.questionFormat = CustomExerciseBuilder.questionFormat(for: exerciseType)

        // Update image
        if exerciseType == .audioToLetter {
            // Letters have no picture — drop any stored one.
            if let oldPath = exercise.questionAssetImg,
               !isAssetCatalogImage(oldPath) {
                deleteImageFromDocuments(oldPath)
            }
            exercise.questionAssetImg = nil
        } else if hasChangedImage {
            // Delete old image file if it exists
            if let oldPath = exercise.questionAssetImg,
               !isAssetCatalogImage(oldPath) {
                deleteImageFromDocuments(oldPath)
            }

            // Save new image
            let imagePath: String?

            switch imageSource {
            case .asset:
                imagePath = trimmedAssetName.isEmpty ? nil : trimmedAssetName

            case .camera:
                imagePath = saveImageToDocuments(capturedImage, prefix: "camera")

            case .library:
                imagePath = saveImageToDocuments(selectedLibraryImage, prefix: "library")
            }

            exercise.questionAssetImg = imagePath
        }

        // Regenerate multiple-choice options where needed. The nil/empty check
        // also self-heals custom exercises created before options existed.
        switch exerciseType {
        case .audioToLetter:
            if typeChanged || answerChanged || (exercise.options?.isEmpty ?? true) {
                exercise.options = CustomExerciseBuilder.letterOptions(for: finalAnswer)
            }
        case .wordToPicture:
            if typeChanged || hasChangedImage || (exercise.options?.isEmpty ?? true),
               let asset = exercise.questionAssetImg {
                exercise.options = CustomExerciseBuilder.pictureOptions(for: asset)
            }
        case .keyboard, .dragAndDrop:
            exercise.options = nil
        }

        exercise.hint = CustomExerciseBuilder.derivedHint(for: exerciseType, answer: finalAnswer)
        if exercise.languageCode == nil {
            exercise.languageCode = selectedLanguageForGuessing
        }

        dismiss()
    }
    
    private func isAssetCatalogImage(_ path: String) -> Bool {
        // If the image can be loaded from the asset catalog, it's an asset
        return UIImage(named: path) != nil
    }
    
    private func deleteImageFromDocuments(_ filename: String) {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsPath.appendingPathComponent(filename)
        
        try? FileManager.default.removeItem(at: fileURL)
    }
    
    private func saveImageToDocuments(_ image: UIImage?, prefix: String) -> String? {
        guard let image = image,
              let data = image.jpegData(compressionQuality: 0.8) else {
            return nil
        }
        
        let filename = "\(prefix)_\(UUID().uuidString).jpg"
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsPath.appendingPathComponent(filename)
        
        do {
            try data.write(to: fileURL)
            return filename
        } catch {
            print("Error saving image: \(error)")
            return nil
        }
    }
    
    private func loadImage(from path: String) -> Image? {
        // First, try to load from asset catalog
        if UIImage(named: path) != nil {
            return Image(path)
        }
        
        // Then, try to load from documents directory
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsPath.appendingPathComponent(path)
        
        if let uiImage = UIImage(contentsOfFile: fileURL.path) {
            return Image(uiImage: uiImage)
        }
        
        return nil
    }
}

// MARK: - Asset Image Preview
/// Previews an image from the app's bundled asset catalog by name.
///
/// The asset-catalog source does NOT generate an image — it only displays one
/// that already ships inside `Assets.xcassets` (e.g. "cat", "dog", "apple").
/// If the trimmed name doesn't match a bundled asset exactly (names are
/// case-sensitive), we show a clear "not found" hint instead of rendering
/// nothing, so it's obvious the name needs to match an existing asset.
struct AssetImagePreview: View {
    let assetName: String

    private var trimmedName: String {
        assetName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        if trimmedName.isEmpty {
            EmptyView()
        } else if UIImage(named: trimmedName) != nil {
            Image(trimmedName)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 200)
                .cornerRadius(8)
        } else {
            HStack(spacing: 12) {
                Image(systemName: "questionmark.square.dashed")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("No bundled image named “\(trimmedName)”")
                        .font(.subheadline)
                    Text("App pictures are the images that come with the app. Use Photo Library or Camera for your own pictures.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

// MARK: - Exercise Type Grid
/// 2×2 grid replacement for the segmented type picker — the four type names
/// are too long to fit side by side on a phone without truncating.
struct ExerciseTypeGrid: View {
    @Binding var selection: ExerciseType

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(ExerciseType.allCases, id: \.self) { type in
                Button {
                    selection = type
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: type.icon)
                            .font(.title3)
                        Text(type.rawValue)
                            .font(.caption.weight(.semibold))
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(selection == type ? Color.accentColor.opacity(0.18) : Color(.tertiarySystemFill))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(selection == type ? Color.accentColor : .clear, lineWidth: 2)
                    )
                }
                .buttonStyle(.plain)
                .foregroundStyle(selection == type ? Color.accentColor : .primary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Custom Exercise Builder
/// Shared logic for parent-created exercises. Mirrors the option/hint rules
/// used by the default-curriculum generator in SettingsView so custom
/// exercises behave identically at play time.
enum CustomExerciseBuilder {
    static let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map(String.init)

    /// Every picture bundled in the asset catalog, derived from the curriculum
    /// word lists (asset names are shared across languages).
    static let allBundledAssets: [String] = {
        let names = typingCurricula.values.flatMap { levels in
            levels.flatMap { $0.words.map(\.asset) }
        }
        return Array(Set(names)).sorted()
    }()

    /// Four letter choices for a Listen & Pick exercise: the target letter
    /// plus three random distractors, shuffled.
    static func letterOptions(for answer: String) -> [String] {
        let target = answer.uppercased()
        let distractors = alphabet.filter { $0 != target }.shuffled().prefix(3)
        return (Array(distractors) + [target]).shuffled()
    }

    /// Four picture choices for a Word to Picture exercise: the answer asset
    /// plus three random distractor assets, shuffled.
    static func pictureOptions(for answerAsset: String) -> [String] {
        let distractors = allBundledAssets.filter { $0 != answerAsset }.shuffled().prefix(3)
        return (Array(distractors) + [answerAsset]).shuffled()
    }

    static func questionFormat(for type: ExerciseType) -> QuestionFormat {
        switch type {
        case .audioToLetter:
            return QuestionFormat(showPicture: false, showSpeaker: true, exerciseTypeRaw: type)
        case .wordToPicture:
            return QuestionFormat(showPicture: false, showSpeaker: false, exerciseTypeRaw: type)
        case .keyboard, .dragAndDrop:
            return QuestionFormat(showPicture: true, showSpeaker: true, exerciseTypeRaw: type)
        }
    }

    /// Spaced-out spelling hint ("CAT" → "C A T") for spelling exercises;
    /// the other types don't use hints.
    static func derivedHint(for type: ExerciseType, answer: String) -> String? {
        switch type {
        case .keyboard, .dragAndDrop:
            return answer.isEmpty ? nil : answer.uppercased().map(String.init).joined(separator: " ")
        case .audioToLetter, .wordToPicture:
            return nil
        }
    }
}

// MARK: - Bundled Asset Picker
/// Searchable grid of every picture that ships in the asset catalog, so
/// parents can browse instead of typing asset names by hand.
struct BundledAssetPickerView: View {
    @Binding var selectedAsset: String
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var filteredAssets: [String] {
        guard !searchText.isEmpty else { return CustomExerciseBuilder.allBundledAssets }
        return CustomExerciseBuilder.allBundledAssets.filter {
            $0.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))], spacing: 12) {
                    ForEach(filteredAssets, id: \.self) { asset in
                        Button {
                            selectedAsset = asset
                            dismiss()
                        } label: {
                            VStack(spacing: 4) {
                                Image(asset)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(height: 70)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                Text(asset)
                                    .font(.caption2)
                                    .lineLimit(1)
                            }
                            .padding(6)
                            .frame(maxWidth: .infinity)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(asset == selectedAsset ? Color.accentColor.opacity(0.18) : Color(.tertiarySystemFill))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .strokeBorder(asset == selectedAsset ? Color.accentColor : .clear, lineWidth: 2)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .searchable(text: $searchText, prompt: "Search pictures")
            .navigationTitle("App Pictures")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Quick Add Words
/// Bulk entry for spelling exercises: paste or type a list of words, and each
/// becomes a keyboard exercise. Words matching a bundled picture get it
/// automatically; duplicates already in the module are skipped.
struct QuickAddWordsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let module: QuizModule

    @AppStorage("selectedLanguageForGuessing") private var selectedLanguageForGuessing: String = "en-US"
    @State private var wordsText = ""
    @State private var result: QuickAddResult?

    struct QuickAddResult {
        var withPicture: [String] = []
        var withoutPicture: [String] = []
        var skipped: [String] = []
        var totalAdded: Int { withPicture.count + withoutPicture.count }
    }

    private var parsedWords: [String] {
        var seen = Set<String>()
        return wordsText
            .components(separatedBy: CharacterSet(charactersIn: ",\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let result {
                    summarySections(result)
                } else {
                    Section {
                        TextEditor(text: $wordsText)
                            .frame(minHeight: 140)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    } header: {
                        Text("Words")
                    } footer: {
                        Text("One word per line, or separated by commas. Each word becomes a spelling exercise; words matching a built-in picture get it automatically.")
                    }
                }
            }
            .navigationTitle("Quick Add Words")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(result == nil ? "Cancel" : "Done") { dismiss() }
                }

                if result == nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Add Words") { addWords() }
                            .disabled(parsedWords.isEmpty)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func summarySections(_ result: QuickAddResult) -> some View {
        Section {
            Label("Added \(result.totalAdded) exercise(s)", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        }

        if !result.withoutPicture.isEmpty {
            Section {
                ForEach(result.withoutPicture, id: \.self) { Text($0) }
            } header: {
                Text("No matching picture")
            } footer: {
                Text("These were added without a picture — you can attach a photo later via Edit.")
            }
        }

        if !result.skipped.isEmpty {
            Section {
                ForEach(result.skipped, id: \.self) { Text($0) }
            } header: {
                Text("Skipped (already in this module)")
            }
        }
    }

    private func addWords() {
        var outcome = QuickAddResult()
        let assetSet = Set(CustomExerciseBuilder.allBundledAssets)

        for word in parsedWords {
            let alreadyExists = module.exercises.contains {
                $0.answer?.lowercased() == word.lowercased()
                    && PlayDifficulty.hard.includes($0.questionFormat.exerciseTypeRaw)
            }
            if alreadyExists {
                outcome.skipped.append(word)
                continue
            }

            let asset = assetSet.contains(word.lowercased()) ? word.lowercased() : nil
            let exercise = QuizExercise(
                questionAssetImg: asset,
                hint: CustomExerciseBuilder.derivedHint(for: .keyboard, answer: word),
                answer: word,
                languageCode: selectedLanguageForGuessing,
                questionFomat: QuestionFormat(showPicture: asset != nil, showSpeaker: true, exerciseTypeRaw: .keyboard),
                module: module
            )
            modelContext.insert(exercise)
            module.exercises.append(exercise)

            if asset != nil {
                outcome.withPicture.append(word)
            } else {
                outcome.withoutPicture.append(word)
            }
        }

        result = outcome
    }
}

// MARK: - Image Picker
struct ImagePicker: UIViewControllerRepresentable {
    let sourceType: UIImagePickerController.SourceType
    @Binding var selectedImage: UIImage?
    @Environment(\.dismiss) private var dismiss
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        
        init(_ parent: ImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.selectedImage = image
            }
            parent.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
