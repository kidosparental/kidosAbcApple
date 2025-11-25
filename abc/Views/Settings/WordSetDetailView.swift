//
//  WordSetView.swift
//  abc
//
//  Created by Ansis Atteka on 11/22/25.
//

import SwiftUI
import SwiftData

struct WordSetDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var wordSet: WordSet

    var body: some View {
        List {
            Section(header: Text("Details")) {
                TextField("Name", text: $wordSet.wordSetName)
            }
            
            Section(
                header:
                    
                    
                    HStack {
                        Text("Words in \(wordSet.wordSetName)")
                            .font(.headline)
                        Spacer()

                        Button(action: addItem) {
                            Image(systemName: "plus.circle.fill")
                        }
                        // .plain button style looks best in a list header
                        .buttonStyle(.plain)
                        
                    }
                
            ) {
                ForEach(wordSet.words) { item in
                    NavigationLink {
                        WordDetailView(word: item)
                    } label: {
                        Text(item.word)
                    }
                }
                .onDelete(perform: deleteItems)
            }
        }
    }
    
    private func addItem() {
        withAnimation {
            let newWord = Word(word: "Untitled")
            newWord.wordSet = wordSet
            wordSet.words.append(newWord)
            modelContext.insert(newWord)
        }
    }

    private func deleteItems(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                modelContext.delete(wordSet.words[index])
            }
        }
    }
}

#Preview {
    //WordSetDetailView()
}
