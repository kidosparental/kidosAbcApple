//
//  GeneralSettings.swift
//  abc
//

import SwiftUI
import SwiftData

struct GeneralSettings: View {
    @AppStorage("selectedLanguageForGuessing") private var selectedLanguageForGuessing: String = "en-US"
    @AppStorage("showPictureGlobal") private var showPictureGlobal: Bool = true
    @AppStorage("showSpeakerGlobal") private var showSpeakerGlobal: Bool = true

    @Environment(\.modelContext) private var modelContext
    @Query private var quizModules: [QuizModule]

    /// Custom binding so the relocalize step runs *synchronously* whenever a
    /// new language is picked. Hooking `.onChange(of:)` on the Picker proved
    /// unreliable inside a Form — the closure didn't always fire.
    private var languageBinding: Binding<String> {
        Binding(
            get: { selectedLanguageForGuessing },
            set: { newValue in
                let oldValue = selectedLanguageForGuessing
                guard oldValue != newValue else { return }
                selectedLanguageForGuessing = newValue
                relocalizeCurriculum(from: oldValue, to: newValue)
            }
        )
    }

    var body: some View {
        Form {
            Section {
                Picker("Language", selection: languageBinding) {
                    ForEach(supportedLanguages, id: \.code) { language in
                        Text(language.name).tag(language.code)
                    }
                }
            } header: {
                Text("Language")
            } footer: {
                Text("Used for text-to-speech and curriculum content. Default modules (and their exercises) rewrite to match the selected language; modules you created yourself are left alone.")
            }

            Section {
                Toggle(isOn: $showPictureGlobal) {
                    HStack(spacing: 12) {
                        Image(systemName: "photo.fill")
                            .foregroundStyle(.blue)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Show Picture")
                            Text("Display images to help identify words")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Toggle(isOn: $showSpeakerGlobal) {
                    HStack(spacing: 12) {
                        Image(systemName: "speaker.wave.2.fill")
                            .foregroundStyle(.green)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Show Speaker Button")
                            Text("Enable text-to-speech pronunciation")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Display")
            }
        }
        .navigationTitle("General")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Rewrites every default-curriculum module + exercise it can identify to
    /// the `newLanguage` counterpart. Matching is asset-based (assets are
    /// language-invariant), so user progress is preserved and custom modules
    /// — anything whose title doesn't match a known curriculum level — are
    /// left untouched. The function searches *every* curriculum to find a
    /// module's source level, so it still works after the user has flipped
    /// between languages that don't all have curriculum data.
    private func relocalizeCurriculum(from oldLanguage: String, to newLanguage: String) {
        guard oldLanguage != newLanguage else { return }

        let difficultySuffixes = [" — Easy", " — Medium", " — Hard"]
        let newCurriculum = typingCurricula[newLanguage]

        // Fetch the modules straight from the context — `@Query` results can
        // lag behind a write batched in the same runloop, which was masking
        // the relocalization in some flows.
        let modules: [QuizModule]
        do {
            modules = try modelContext.fetch(FetchDescriptor<QuizModule>())
        } catch {
            print("relocalize: fetch failed: \(error)")
            return
        }

        for module in modules {
            // Strip any difficulty suffix so we can match against the bare
            // level title.
            var baseTitle = module.title
            var foundSuffix = ""
            for suffix in difficultySuffixes where baseTitle.hasSuffix(suffix) {
                foundSuffix = suffix
                baseTitle = String(baseTitle.dropLast(suffix.count))
                break
            }

            // Find a level in *any* known language whose title matches —
            // that's the module's source. Custom modules won't match and are
            // left alone.
            var sourceLevel: TypingLevel? = nil
            for curriculum in typingCurricula.values {
                if let level = curriculum.first(where: { $0.title == baseTitle }) {
                    sourceLevel = level
                    break
                }
            }
            guard let sourceLevel else { continue }

            // The new language may not have a curriculum at all — in that
            // case keep the existing title but still re-tag TTS so the
            // speaker reads in the user's chosen language.
            guard let newCurriculum,
                  let newLevel = newCurriculum.first(where: { $0.id == sourceLevel.id }) else {
                for exercise in module.exercises {
                    exercise.languageCode = newLanguage
                }
                continue
            }

            module.title = newLevel.title + foundSuffix

            for exercise in module.exercises {
                exercise.languageCode = newLanguage

                // Resolve the exercise's answer to a language-invariant asset
                // by searching every curriculum's matching level for a word
                // whose display matches.
                guard let answer = exercise.answer else { continue }
                var asset: String? = nil
                for curriculum in typingCurricula.values {
                    if let level = curriculum.first(where: { $0.id == sourceLevel.id }),
                       let word = level.words.first(where: { $0.display == answer }) {
                        asset = word.asset
                        break
                    }
                }
                guard let asset,
                      let newWord = newLevel.words.first(where: { $0.asset == asset }) else {
                    continue
                }

                exercise.answer = newWord.display
                if exercise.hint != nil {
                    exercise.hint = newWord.display
                        .uppercased()
                        .map { String($0) }
                        .joined(separator: " ")
                }
            }
        }

        do {
            try modelContext.save()
        } catch {
            print("relocalize: save failed: \(error)")
        }
    }
}

#Preview {
    NavigationStack { GeneralSettings() }
}
