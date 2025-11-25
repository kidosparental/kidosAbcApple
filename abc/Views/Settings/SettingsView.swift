//
//  ContentView.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import SwiftUI
import SwiftData
import StoreKit


struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var wordSets: [WordSet]

    var body: some View {

        List {
            NavigationLink() {
                AppleScreenTimeSettings()
            } label: {
                Text("Parental Controls")
            }
            NavigationLink() {
                TutorSettings()
            } label: {
                Text("Tutor Settings")
            }
            Section(
                header:
                    
                    
                    HStack {
                        Text("WordSets")
                            .font(.headline)
                        Spacer()

                        Button(action: addItem) {
                            Image(systemName: "plus.circle.fill")
                        }
                        // .plain button style looks best in a list header
                        .buttonStyle(.plain)
                        
                    }
                
            ) {
                ForEach(wordSets) { item in
                    NavigationLink {
                        WordSetDetailView(wordSet: item)
                    } label: {
                        Text(item.wordSetName)
                    }
                }
                .onDelete(perform: deleteItems)
            }
        }
    }

    private func addItem() {
        withAnimation {
            let newItem = WordSet(wordSetName: "Untitled")
            modelContext.insert(newItem)
        }
    }

    private func deleteItems(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                modelContext.delete(wordSets[index])
            }
        }
    }
    
}

#Preview {
    SettingsView()
        .modelContainer(for: Word.self, inMemory: true)
}
