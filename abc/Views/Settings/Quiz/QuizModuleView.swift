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
    @State private var exerciseToEdit: QuizExercise?
    @State private var practiceThisSet = false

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
            } header: {
                Text("Module Info")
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
                        }
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
                .onDelete(perform: deleteExercises)
                
                Button {
                    showAddExercise = true
                } label: {
                    Label("Add Exercise", systemImage: "plus.circle.fill")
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
        .sheet(item: $exerciseToEdit) { exercise in
            EditExerciseView(exercise: exercise)
        }
        .fullScreenCover(isPresented: $practiceThisSet) {
            MainView(restrictedModule: module) {
                practiceThisSet = false
            }
        }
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
    
    @State private var answer = ""
    @State private var exerciseType: ExerciseType = .keyboard
    @State private var imageSource: ImageSource = .asset
    @State private var assetName = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var capturedImage: UIImage?
    @State private var selectedLibraryImage: UIImage?
    
    enum ImageSource {
        case asset, camera, library
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Exercise Type", selection: $exerciseType) {
                        ForEach(ExerciseType.allCases, id: \.self) { type in
                            Label(type.rawValue, systemImage: type.icon)
                                .tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Type")
                }
                
                Section {
                    Picker("Image Source", selection: $imageSource) {
                        Label("Asset Catalog", systemImage: "photo.stack")
                            .tag(ImageSource.asset)
                        Label("Camera", systemImage: "camera")
                            .tag(ImageSource.camera)
                        Label("Photo Library", systemImage: "photo.on.rectangle")
                            .tag(ImageSource.library)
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
                
                Section {
                    TextField("Answer", text: $answer, axis: .vertical)
                        .lineLimit(3...6)
                } header: {
                    Text("Answer")
                }
            }
            .navigationTitle("Add Exercise")
            .navigationBarTitleDisplayMode(.inline)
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
        }
    }
    
    @ViewBuilder
    private var assetSourceView: some View {
        TextField("Asset Name", text: $assetName)
            .autocorrectionDisabled()
        
        if !assetName.isEmpty {
            Image(assetName)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 200)
                .cornerRadius(8)
        }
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
        switch imageSource {
        case .asset:
            return !assetName.isEmpty
        case .camera:
            return capturedImage != nil
        case .library:
            return selectedLibraryImage != nil
        }
    }
    
    private func addExercise() {
        let imagePath: String?
        
        switch imageSource {
        case .asset:
            imagePath = assetName
            
        case .camera:
            imagePath = saveImageToDocuments(capturedImage, prefix: "camera")
            
        case .library:
            imagePath = saveImageToDocuments(selectedLibraryImage, prefix: "library")
        }
        
        let questionFormat = QuestionFormat(showPicture: true, showSpeaker: true, exerciseTypeRaw: exerciseType)
        
        let exercise = QuizExercise(
            questionAssetImg: imagePath,
            hint: nil, //TODO: must be able to add hint
            answer: answer.isEmpty ? nil : answer,
            questionFomat: questionFormat,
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
    
    @State private var answer: String
    @State private var exerciseType: ExerciseType
    @State private var imageSource: ImageSource = .asset
    @State private var assetName: String
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showCamera = false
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
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Exercise Type", selection: $exerciseType) {
                        ForEach(ExerciseType.allCases, id: \.self) { type in
                            Label(type.rawValue, systemImage: type.icon)
                                .tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Type")
                }
                
                Section {
                    Picker("Image Source", selection: $imageSource) {
                        Label("Asset Catalog", systemImage: "photo.stack")
                            .tag(ImageSource.asset)
                        Label("Camera", systemImage: "camera")
                            .tag(ImageSource.camera)
                        Label("Photo Library", systemImage: "photo.on.rectangle")
                            .tag(ImageSource.library)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: imageSource) { _, _ in
                        hasChangedImage = true
                    }
                } header: {
                    Text("Question Image")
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
                }
                
                Section {
                    TextField("Answer", text: $answer, axis: .vertical)
                        .lineLimit(3...6)
                } header: {
                    Text("Answer")
                }
            }
            .navigationTitle("Edit Exercise")
            .navigationBarTitleDisplayMode(.inline)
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
                }
            }
            .sheet(isPresented: $showCamera) {
                ImagePicker(sourceType: .camera, selectedImage: $capturedImage)
            }
        }
    }
    
    @ViewBuilder
    private var assetSourceView: some View {
        TextField("Asset Name", text: $assetName)
            .autocorrectionDisabled()
            .onChange(of: assetName) { _, _ in
                hasChangedImage = true
            }
        
        if !assetName.isEmpty {
            Image(assetName)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 200)
                .cornerRadius(8)
        }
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
        // Update answer
        exercise.answer = answer.isEmpty ? nil : answer
        
        // Update exercise type
        exercise.questionFormat.exerciseTypeRaw = exerciseType
        
        // Update image if changed
        if hasChangedImage {
            // Delete old image file if it exists
            if let oldPath = exercise.questionAssetImg,
               !isAssetCatalogImage(oldPath) {
                deleteImageFromDocuments(oldPath)
            }
            
            // Save new image
            let imagePath: String?
            
            switch imageSource {
            case .asset:
                imagePath = assetName.isEmpty ? nil : assetName
                
            case .camera:
                imagePath = saveImageToDocuments(capturedImage, prefix: "camera")
                
            case .library:
                imagePath = saveImageToDocuments(selectedLibraryImage, prefix: "library")
            }
            
            exercise.questionAssetImg = imagePath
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
