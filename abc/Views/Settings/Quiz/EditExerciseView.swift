//
//  EditExerciseView.swift
//  abc
//
//  Parent form for editing an existing exercise: change type, picture, or
//  answer; multiple-choice options regenerate as needed.
//

import SwiftUI
import SwiftData
import PhotosUI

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
            return false // legacy decode-only case, not editable into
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

                            if let image = ExerciseImageStore.loadImage(from: currentImagePath) {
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

                Section {
                    TextField(exerciseType == .wordToPicture ? "Word shown to the child" : "Answer", text: $answer)
                        .submitLabel(.done)
                        .onSubmit {
                            saveChanges()
                        }
                } header: {
                    Text("Answer")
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
        let finalAnswer = trimmedAnswer

        exercise.answer = finalAnswer
        // Replace the whole format so showPicture/showSpeaker track the type.
        exercise.questionFormat = CustomExerciseBuilder.questionFormat(for: exerciseType)

        // Update image
        if hasChangedImage {
            // Delete old image file if it exists
            if let oldPath = exercise.questionAssetImg,
               !ExerciseImageStore.isAssetCatalogImage(oldPath) {
                ExerciseImageStore.deleteFromDocuments(oldPath)
            }

            // Save new image
            let imagePath: String?

            switch imageSource {
            case .asset:
                imagePath = trimmedAssetName.isEmpty ? nil : trimmedAssetName

            case .camera:
                imagePath = ExerciseImageStore.saveToDocuments(capturedImage, prefix: "camera")

            case .library:
                imagePath = ExerciseImageStore.saveToDocuments(selectedLibraryImage, prefix: "library")
            }

            exercise.questionAssetImg = imagePath
        }

        // Regenerate multiple-choice options where needed. The nil/empty check
        // also self-heals custom exercises created before options existed.
        switch exerciseType {
        case .wordToPicture:
            if typeChanged || hasChangedImage || (exercise.options?.isEmpty ?? true),
               let asset = exercise.questionAssetImg {
                exercise.options = CustomExerciseBuilder.pictureOptions(for: asset)
            }
        case .keyboard, .dragAndDrop, .audioToLetter:
            exercise.options = nil
        }

        exercise.hint = CustomExerciseBuilder.derivedHint(for: exerciseType, answer: finalAnswer)
        if exercise.languageCode == nil {
            exercise.languageCode = selectedLanguageForGuessing
        }

        dismiss()
    }
}
