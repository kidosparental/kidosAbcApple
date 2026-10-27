//
//  AIWordSetsSection.swift
//  abc
//
//  Settings UI for on-device AI word-set generation: make a new set,
//  choose whether new sets need review, and approve/delete pending ones.
//  Renders nothing when Apple Intelligence is unavailable.
//

import SwiftUI
import SwiftData
import FoundationModels

@available(iOS 26.0, *)
struct AIWordSetsSection: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \QuizModule.order) private var quizModules: [QuizModule]

    @AppStorage("reviewAIModules") private var reviewAIModules = true
    @AppStorage("selectedLanguageForGuessing") private var selectedLanguageForGuessing: String = "en-US"
    @AppStorage("childLevelHighWaterMark") private var childLevelHighWaterMark = 0

    @State private var theme = ""
    @State private var isGenerating = false
    @State private var resultMessage = ""
    @State private var showResultAlert = false
    // The system model is Observable — reading availability in `body` keeps
    // the section in sync if the model becomes ready while Settings is open.
    // (Caching it in @State + .onAppear never works here: when the cached
    // value is false the section renders nothing, and .onAppear doesn't fire
    // on a view that renders nothing.)
    private let model = SystemLanguageModel.default

    private var pendingModules: [QuizModule] {
        quizModules.filter { $0.generatedByAI && !$0.isApproved }
    }

    var body: some View {
        Group {
            if case .available = model.availability {
                Section {
                    TextField("Theme (optional) — e.g. ocean, space", text: $theme)
                        .autocorrectionDisabled()

                    Button {
                        generateSet()
                    } label: {
                        HStack {
                            if isGenerating {
                                ProgressView()
                                Text("Making a word set…")
                            } else {
                                Label("Make a New Word Set", systemImage: "sparkles")
                            }
                        }
                    }
                    .disabled(isGenerating)

                    Toggle("Review new sets first", isOn: $reviewAIModules)
                } header: {
                    Text("AI Word Sets")
                } footer: {
                    Text("Made on this device with Apple Intelligence, using words at your child's current level. With review on, new sets wait below until you approve them.")
                }

                if !pendingModules.isEmpty {
                    Section {
                        ForEach(pendingModules) { module in
                            pendingRow(module)
                        }
                    } header: {
                        Text("Waiting for Review")
                    }
                }
            }
        }
        .alert("AI Word Sets", isPresented: $showResultAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(resultMessage)
        }
    }

    @ViewBuilder
    private func pendingRow(_ module: QuizModule) -> some View {
        let words = wordList(module)
        VStack(alignment: .leading, spacing: 6) {
            Text(module.title)
                .font(.body.weight(.semibold))
            Text("Words in this set (\(words.count)):")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(words.joined(separator: ", "))
                .font(.footnote)
            HStack(spacing: 12) {
                Button("Approve") {
                    module.isApproved = true
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button("Delete", role: .destructive) {
                    modelContext.delete(module)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
    }

    /// The set's distinct words in exercise order (each word has two
    /// exercises, so dedupe for display).
    private func wordList(_ module: QuizModule) -> [String] {
        var seen = Set<String>()
        var words: [String] = []
        for exercise in module.exercises {
            if let answer = exercise.answer?.lowercased(), seen.insert(answer).inserted {
                words.append(answer)
            }
        }
        return words
    }

    private func generateSet() {
        isGenerating = true
        let requestedTheme = theme
        Task {
            do {
                let module = try await ModuleGenerator.generateWordSet(
                    theme: requestedTheme,
                    modules: quizModules,
                    languageCode: selectedLanguageForGuessing,
                    approved: !reviewAIModules,
                    highWaterMark: childLevelHighWaterMark,
                    in: modelContext
                )
                resultMessage = reviewAIModules
                    ? "\"\(module.title)\" is ready for your review below."
                    : "\"\(module.title)\" was added and is ready to play."
            } catch {
                resultMessage = error.localizedDescription
            }
            isGenerating = false
            showResultAlert = true
        }
    }
}
