//
//  WordDetailView.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import SwiftUI
import PhotosUI
import SwiftData
import UIKit

struct WordDetailView: View {
    @Bindable var word: Word
    @Environment(\.dismiss) private var dismiss
     
    // State for the PhotosPicker
    @State private var selectedItem: PhotosPickerItem?
    
    // State to show the camera sheet
    @State private var isShowingCamera = false
    
    // State for image import error
    @State private var importError: Error?
    @State private var isShowingImportError = false
    
    // State for delete confirmation
    @State private var showingDeleteConfirmation = false
    
    /// Checks if the device has a camera
    private var isCameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        Form {
            // MARK: - Image Section
            Section {
                WordImageView(imageData: word.imageData)
                    .frame(height: 280)
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            
            // MARK: - Word Input Section
            Section("Word") {
                TextField("Enter word", text: $word.word)
                    .font(.body)
                    .autocorrectionDisabled()
            }
            
            // MARK: - Actions Section
            Section("Image Actions") {
                // Photo Library Button
                PhotosPicker(
                    selection: $selectedItem,
                    matching: .images,
                    photoLibrary: .shared()
                ) {
                    Label("Choose from Library", systemImage: "photo.on.rectangle")
                }
                
                // Camera Button
                Button {
                    isShowingCamera = true
                    let generator = UIImpactFeedbackGenerator(style: .light)
                    generator.impactOccurred()
                } label: {
                    Label("Take Picture", systemImage: "camera")
                }
                .disabled(!isCameraAvailable)
                
                // Remove Image Button
                if word.imageData != nil {
                    Button(role: .destructive) {
                        showingDeleteConfirmation = true
                        let generator = UIImpactFeedbackGenerator(style: .light)
                        generator.impactOccurred()
                    } label: {
                        Label("Remove Image", systemImage: "trash")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.black)
        .navigationTitle("Edit Word")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selectedItem) { _, newItem in
            guard let newItem else { return }
            Task {
                do {
                    if let data = try await newItem.loadTransferable(type: Data.self) {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                            word.imageData = data
                        }
                        // Haptic feedback
                        let generator = UINotificationFeedbackGenerator()
                        generator.notificationOccurred(.success)
                    }
                } catch {
                    print("Failed to load image: \(error)")
                    importError = error
                    isShowingImportError = true
                }
            }
        }
        .sheet(isPresented: $isShowingCamera) {
            ImagePicker(selectedImageData: $word.imageData)
                .ignoresSafeArea()
        }
        .alert("Image Import Failed", isPresented: $isShowingImportError, presenting: importError) { _ in
            Button("OK") {}
        } message: { error in
            Text(error.localizedDescription)
        }
        .confirmationDialog(
            "Remove Image",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                    word.imageData = nil
                    selectedItem = nil
                }
                let generator = UIImpactFeedbackGenerator(style: .medium)
                generator.impactOccurred()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to remove this image?")
        }
    }
}

// MARK: - Helper Image View
struct WordImageView: View {
    let imageData: Data?

    var body: some View {
        if let imageData, let uiImage = UIImage(data: imageData) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.vertical, 8)
        } else {
            // Placeholder view
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.secondary.opacity(0.1))
                
                VStack(spacing: 12) {
                    Image(systemName: "photo.badge.plus")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    
                    Text("No Image")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 8)
        }
    }
}

// MARK: - Camera Picker
struct ImagePicker: UIViewControllerRepresentable {
    @Binding var selectedImageData: Data?
    @Environment(\.dismiss) var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }
     
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
     
    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }
     
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
         
        init(parent: ImagePicker) {
            self.parent = parent
        }
         
        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                parent.selectedImageData = image.jpegData(compressionQuality: 0.8)
                
                // Haptic feedback
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)
            }
            parent.dismiss()
        }
         
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - Preview
#Preview {
    do {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: Word.self, configurations: config)
         
        let exampleWord = Word(word: "Apple")
        container.mainContext.insert(exampleWord)
         
        return NavigationStack {
            WordDetailView(word: exampleWord)
        }
        .modelContainer(container)
    } catch {
        return Text("Failed to create preview: \(error.localizedDescription)")
    }
}
