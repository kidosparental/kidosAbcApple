//
//  QuickAddWordsView.swift
//  abc
//
//  Bulk entry for spelling exercises: paste or type a list of words, and each
//  becomes a keyboard exercise. Words matching a bundled picture get it
//  automatically; duplicates already in the module are skipped.
//

import SwiftUI
import SwiftData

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
