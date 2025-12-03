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
    @Query private var exercises: [QuizExercise]
    @State private var showAddModule = false
    @State private var newModuleName = ""
    @State private var showGenerateAlert = false
    @State private var generationMessage = ""
    
    var body: some View {
        List {
            // MARK: - Content Generation
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Sample Exercises")
                                .font(.headline)
                            Text("\(exercises.count) exercises loaded")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            generateSampleContent()
                        } label: {
                            Label("Generate", systemImage: "wand.and.stars")
                                .font(.subheadline)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.blue)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    
                    Text("Generate 10 sample typing exercises with images (cow, car, dog, etc.)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
            } header: {
                Text("Content")
            }
            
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
        .alert("Content Generated", isPresented: $showGenerateAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(generationMessage)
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
    
    private func generateSampleContent() {
        let exercisesToLoad = [
            ("cow", "cow"),
            ("car", "car"),
            ("dog", "dog"),
            ("cat", "cat"),
            ("hat", "hat"),
            ("tree", "tree"),
            ("sun", "sun"),
            ("bus", "bus"),
            ("pig", "pig"),
            ("cup", "cup")
        ]
        
        var addedCount = 0
        
        for (imageName, answer) in exercisesToLoad {
            // Check if exercise already exists
            let existingExercise = exercises.first { 
                $0.questionAssetImg == imageName && $0.answer == answer 
            }
            
            if existingExercise == nil {
                let newExercise = QuizExercise(
                    questionAssetImg: imageName,
                    answer: answer,
                    module: nil
                )
                modelContext.insert(newExercise)
                addedCount += 1
            }
        }
        
        // Save the context
        do {
            try modelContext.save()
            
            if addedCount > 0 {
                generationMessage = "Successfully added \(addedCount) new exercise(s)!"
            } else {
                generationMessage = "All sample exercises already exist. Total: \(exercises.count)"
            }
        } catch {
            generationMessage = "Error saving exercises: \(error.localizedDescription)"
        }
        
        showGenerateAlert = true
    }
}
