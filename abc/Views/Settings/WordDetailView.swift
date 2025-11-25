//
//  WordDetailView.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import SwiftUI
import PhotosUI
import SwiftData // Assuming 'Word' is a SwiftData @Model given @Bindable

// MARK: - Word Model (Mock for Preview)
// Assuming you have a SwiftData model like this in your project:
/*
@Model
final class Word {
    var word: String
    @Attribute(.externalStorage) var imageData: Data?
     
    init(word: String, imageData: Data? = nil) {
        self.word = word
        self.imageData = imageData
    }
}
*/

struct WordDetailView: View {
    @Bindable var word: Word
     
    // State for the PhotosPicker
    @State private var selectedItem: PhotosPickerItem?
    
    // State to show the camera sheet
    @State private var isShowingCamera = false
    
    // State for image import error
    @State private var importError: Error?
    @State private var isShowingImportError = false
    
    /// Checks if the device has a camera
    private var isCameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        // Use Form for better semantics and styling on data entry views
        Form {
            Section("Word") {
                TextField("Enter word", text: $word.word)
                    .autocorrectionDisabled()
            }
             
            Section("Image") {
                // 1. Reusable Image View
                // This view displays the image or a placeholder
                WordImageView(imageData: word.imageData)
                    .frame(height: 200)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle()) // Ensures the whole area is tappable if needed

                // 2. PhotosPicker Button
                PhotosPicker(
                    selection: $selectedItem,
                    matching: .images,
                    photoLibrary: .shared()
                ) {
                    // Using a Label provides text and a system image
                    Label("Choose from Library", systemImage: "photo.on.rectangle")
                }
                .tint(.primary) // Use primary color for the label
                
                // 3. Camera Button
                Button {
                    isShowingCamera = true
                } label: {
                    Label("Take Picture", systemImage: "camera")
                }
                .disabled(!isCameraAvailable) // Disable if no camera
                
                // 4. Remove Image Button
                if word.imageData != nil {
                    Button(role: .destructive) {
                        withAnimation {
                            word.imageData = nil
                            selectedItem = nil // Clear any lingering selection
                        }
                    } label: {
                        Label("Remove Image", systemImage: "trash")
                    }
                }
            }
        }
        .navigationTitle("Edit Word")
        // Task to load the image data when a new item is selected
        .onChange(of: selectedItem) { _, newItem in
            guard let newItem else { return }
            Task {
                do {
                    if let data = try await newItem.loadTransferable(type: Data.self) {
                        word.imageData = data
                    }
                } catch {
                    // Show an alert to the user on failure
                    print("Failed to load image: \(error)")
                    importError = error
                    isShowingImportError = true
                }
            }
        }
        // Sheet to present the camera
        .sheet(isPresented: $isShowingCamera) {
            ImagePicker(selectedImageData: $word.imageData)
                .ignoresSafeArea()
        }
        // Alert to show image import errors
        .alert("Image Import Failed", isPresented: $isShowingImportError, presenting: importError) { _ in
            Button("OK") {}
        } message: { error in
            Text(error.localizedDescription)
        }
    }
}

// MARK: - Helper Image View

/// A view to display the word's image or a placeholder.
struct WordImageView: View {
    let imageData: Data?

    var body: some View {
        if let imageData, let uiImage = UIImage(data: imageData) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFit()
        } else {
            // Placeholder view
            ZStack {
                Rectangle()
                    .fill(.secondary.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                
                Image(systemName: "photo")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
            }
        }
    }
}


// MARK: - Camera Picker (UIViewControllerRepresentable)
// (Needs to import UIKit)

import UIKit

/// A simple SwiftUI wrapper for UIImagePickerController to use the camera.
struct ImagePicker: UIViewControllerRepresentable {
    @Binding var selectedImageData: Data?
    @Environment(\.dismiss) var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.allowsEditing = false // Set to true if you want to allow cropping
        picker.delegate = context.coordinator
        return picker
    }
     
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {
        // No update needed
    }
     
    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }
     
    // MARK: - Coordinator
     
    /// Handles communication from the UIImagePickerController
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
         
        init(parent: ImagePicker) {
            self.parent = parent
        }
         
        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            // Get the image and convert it to Data
            if let image = info[.originalImage] as? UIImage {
                // Compress the image to save space (0.8 is a good balance)
                parent.selectedImageData = image.jpegData(compressionQuality: 0.8)
            }
            // Dismiss the camera view
            parent.dismiss()
        }
         
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            // Dismiss the camera view if cancelled
            parent.dismiss()
        }
    }
}


// MARK: - Preview

#Preview {
    // This setup is required to preview a view that uses @Bindable with a SwiftData @Model
    do {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: Word.self, configurations: config)
         
        // Create a mock word to edit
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
