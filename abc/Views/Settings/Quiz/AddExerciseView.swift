//
//  AddExerciseView.swift
//  abc
//
//  Parent form for creating a single exercise: pick the type, choose a
//  picture source, enter the answer.
//

import SwiftUI
import SwiftData
import PhotosUI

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

                Section {
                    TextField(exerciseType == .wordToPicture ? "Word shown to the child" : "Answer", text: $answer)
                        .submitLabel(.done)
                        .onSubmit {
                            if canAddExercise { addExercise() }
                        }
                } header: {
                    Text("Answer")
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
            return false // legacy decode-only case, not creatable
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
        let finalAnswer = trimmedAnswer

        switch exerciseType {
        case .audioToLetter:
            imagePath = nil // legacy decode-only case, not creatable

        case .wordToPicture:
            imagePath = trimmedAssetName
            options = CustomExerciseBuilder.pictureOptions(for: trimmedAssetName)

        case .keyboard, .dragAndDrop:
            switch imageSource {
            case .asset:
                imagePath = trimmedAssetName
            case .camera:
                imagePath = ExerciseImageStore.saveToDocuments(capturedImage, prefix: "camera")
            case .library:
                imagePath = ExerciseImageStore.saveToDocuments(selectedLibraryImage, prefix: "library")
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
}
