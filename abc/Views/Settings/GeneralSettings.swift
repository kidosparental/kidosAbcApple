//
//  GeneralSettings.swift
//  abc
//

import SwiftUI

struct GeneralSettings: View {
    @AppStorage("selectedLanguageForGuessing") private var selectedLanguageForGuessing: String = "en-US"
    @AppStorage("showPictureGlobal") private var showPictureGlobal: Bool = true
    @AppStorage("showSpeakerGlobal") private var showSpeakerGlobal: Bool = true

    var body: some View {
        Form {
            Section {
                Picker("Language", selection: $selectedLanguageForGuessing) {
                    ForEach(supportedLanguages, id: \.code) { language in
                        Text(language.name).tag(language.code)
                    }
                }
            } header: {
                Text("Language")
            } footer: {
                Text("Used for text-to-speech and curriculum content.")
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
}

#Preview {
    NavigationStack { GeneralSettings() }
}
