//
//  SettingsView.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \QuizModule.order) private var quizModules: [QuizModule]
    @State private var showAddModule = false
    @State private var newModuleName = ""
    
    var body: some View {
        List {
            // MARK: - Main Settings
            Section {
                NavigationLink {
                    AppleScreenTimeSettings()
                } label: {
                    Text("Parental Controls")
                }
                NavigationLink {
                    TutorSettings()
                } label: {
                    Text("Tutor Settings")
                }

            } header: {
                Text("Configuration")
            }
            Section {
                ForEach(quizModules) { module in
                    NavigationLink {
                        QuizModuleDetailView(module: module)
                    } label: {
                        HStack {
                            Text(module.title)
                            Spacer()
                            Text("\(module.exercises.count) exercises")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete(perform: deleteModules)
                .onMove(perform: moveModules)
                
                Button {
                    showAddModule = true
                } label: {
                    Label("Add Module", systemImage: "plus.circle.fill")
                }
            } header: {
                Text("Quiz Modules")
            }
        }
        .navigationTitle("Settings")
        .toolbar {
            EditButton()
        }
        .alert("Add Quiz Module", isPresented: $showAddModule) {
            TextField("Module Name", text: $newModuleName)
            Button("Cancel", role: .cancel) {
                newModuleName = ""
            }
            Button("Add") {
                addModule()
            }
        } message: {
            Text("Enter a name for the new quiz module")
        }
    }
    
    private func addModule() {
        guard !newModuleName.isEmpty else { return }
        
        let newModule = QuizModule(title: newModuleName, order: quizModules.count)
        modelContext.insert(newModule)
        newModuleName = ""
    }
    
    private func deleteModules(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(quizModules[index])
        }
        reorderModules()
    }
    
    private func moveModules(from source: IndexSet, to destination: Int) {
        var updatedModules = quizModules
        updatedModules.move(fromOffsets: source, toOffset: destination)
        
        for (index, module) in updatedModules.enumerated() {
            module.order = index
        }
    }
    
    private func reorderModules() {
        for (index, module) in quizModules.enumerated() {
            module.order = index
        }
    }
}
