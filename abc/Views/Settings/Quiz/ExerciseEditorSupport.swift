//
//  ExerciseEditorSupport.swift
//  abc
//
//  Shared pieces of the Add/Edit exercise forms: the type grid, the bundled
//  asset preview/picker, the camera picker, the option/hint builder, and the
//  Documents-directory image store.
//

import SwiftUI

// MARK: - Custom Exercise Builder
/// Shared logic for parent-created exercises. Mirrors the option/hint rules
/// used by the default-curriculum generator in SettingsView so custom
/// exercises behave identically at play time.
enum CustomExerciseBuilder {
    /// Every picture bundled in the asset catalog, derived from the curriculum
    /// word lists (asset names are shared across languages).
    static let allBundledAssets: [String] = {
        let names = typingCurricula.values.flatMap { levels in
            levels.flatMap { $0.words.map(\.asset) }
        }
        return Array(Set(names)).sorted()
    }()

    /// Four picture choices for a Word to Picture exercise: the answer asset
    /// plus three random distractor assets, shuffled.
    static func pictureOptions(for answerAsset: String) -> [String] {
        let distractors = allBundledAssets.filter { $0 != answerAsset }.shuffled().prefix(3)
        return (Array(distractors) + [answerAsset]).shuffled()
    }

    static func questionFormat(for type: ExerciseType) -> QuestionFormat {
        switch type {
        case .audioToLetter: // legacy decode-only case, never built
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

// MARK: - Exercise Image Store
/// Where parent-supplied exercise pictures live: camera/library photos are
/// written to the Documents directory; bundled asset-catalog names pass
/// through untouched. Shared by the detail row preview and both editor forms.
enum ExerciseImageStore {
    static func saveToDocuments(_ image: UIImage?, prefix: String) -> String? {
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

    static func deleteFromDocuments(_ filename: String) {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsPath.appendingPathComponent(filename)

        try? FileManager.default.removeItem(at: fileURL)
    }

    /// If the image can be loaded from the asset catalog, it's an asset.
    static func isAssetCatalogImage(_ path: String) -> Bool {
        UIImage(named: path) != nil
    }

    /// Resolve a stored path: asset-catalog name first, then Documents file.
    static func loadImage(from path: String) -> Image? {
        if UIImage(named: path) != nil {
            return Image(path)
        }

        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsPath.appendingPathComponent(path)

        if let uiImage = UIImage(contentsOfFile: fileURL.path) {
            return Image(uiImage: uiImage)
        }

        return nil
    }
}

// MARK: - Exercise Type Grid
/// 2-column grid replacement for the segmented type picker — the type names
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
