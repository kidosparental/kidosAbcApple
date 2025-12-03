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
                            Text("Typing Curriculum")
                                .font(.headline)
                            Text("\(quizModules.count) modules, \(exercises.count) exercises")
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
                    
                    Text("Generate complete typing curriculum with 20 modules and 200 exercises")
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
        // Typing curriculum with 20 levels
        let typingCurriculum = [
            (level: 1, title: "Tiny Trios", words: ["cat", "dog", "bus", "cup", "pig", "hat", "sun", "box", "net", "map"]),
            (level: 2, title: "Body Basics", words: ["eye", "ear", "leg", "arm", "nose", "hand", "foot", "face", "lip", "toe"]),
            (level: 3, title: "Four Letter Fun", words: ["ball", "book", "door", "kite", "milk", "baby", "bird", "lion", "duck", "lamp"]),
            (level: 4, title: "Silent E Surprise", words: ["cake", "bike", "bone", "rose", "gate", "kite", "cube", "tape", "vase", "fire"]),
            (level: 5, title: "Double Trouble", words: ["tree", "moon", "bell", "egg", "spoon", "boot", "bee", "doll", "glass", "grass"]),
            (level: 6, title: "The Great Outdoors", words: ["star", "cloud", "frog", "snow", "rain", "wind", "sand", "rock", "leaf", "plant"]),
            (level: 7, title: "Color World", words: ["red", "blue", "pink", "gold", "gray", "green", "black", "white", "brown", "purple"]),
            (level: 8, title: "Fruit Basket", words: ["kiwi", "lime", "pear", "plum", "apple", "lemon", "melon", "grape", "berry", "peach"]),
            (level: 9, title: "Clothing Collection", words: ["hat", "sock", "shoe", "coat", "vest", "shirt", "dress", "pants", "scarf", "glove"]),
            (level: 10, title: "Home Sweet Home", words: ["chair", "table", "bed", "clock", "couch", "stove", "sink", "lamp", "rug", "desk"]),
            (level: 11, title: "Animal Kingdom I", words: ["horse", "sheep", "goose", "mouse", "tiger", "zebra", "panda", "koala", "camel", "shark"]),
            (level: 12, title: "Yummy Snacks", words: ["pizza", "bread", "candy", "sushi", "toast", "juice", "water", "cookie", "donut", "burger"]),
            (level: 13, title: "On The Move", words: ["car", "boat", "train", "plane", "truck", "taxi", "canoe", "ship", "rocket", "subway"]),
            (level: 14, title: "School Supplies", words: ["pen", "glue", "ruler", "paper", "book", "chalk", "paint", "pencil", "eraser", "crayon"]),
            (level: 15, title: "Compound Connections", words: ["sunflower", "rainbow", "cupcake", "pancake", "starfish", "snowman", "cowboy", "popcorn", "lipstick", "football"]),
            (level: 16, title: "Jobs And People", words: ["chef", "king", "queen", "pilot", "nurse", "judge", "artist", "farmer", "doctor", "police"]),
            (level: 17, title: "Music Makers", words: ["drum", "harp", "tuba", "piano", "flute", "banjo", "cello", "violin", "guitar", "trumpet"]),
            (level: 18, title: "Vegetable Patch", words: ["corn", "peas", "bean", "yam", "onion", "carrot", "potato", "tomato", "radish", "squash"]),
            (level: 19, title: "Animal Kingdom II", words: ["giraffe", "dolphin", "penguin", "octopus", "gorilla", "hamster", "leopard", "lobster", "ostrich", "elephant"]),
            (level: 20, title: "Master Speller", words: ["butterfly", "dinosaur", "astronaut", "umbrella", "telescope", "pineapple", "crocodile", "helicopter", "strawberry", "thermometer"])
        ]
        
        var addedModules = 0
        var addedExercises = 0
        
        for curriculum in typingCurriculum {
            // Check if module already exists
            let existingModule = quizModules.first { 
                $0.title == curriculum.title 
            }
            
            let module: QuizModule
            if let existing = existingModule {
                module = existing
            } else {
                // Create new module
                module = QuizModule(title: curriculum.title, order: curriculum.level - 1)
                modelContext.insert(module)
                addedModules += 1
            }
            
            // Add exercises to module
            for word in curriculum.words {
                // Check if exercise already exists in this module
                let exerciseExists = module.exercises.contains { 
                    $0.answer == word 
                }
                
                if !exerciseExists {
                    let newExercise = QuizExercise(
                        questionAssetImg: word,  // Use word as image asset name
                        answer: word,
                        module: module
                    )
                    modelContext.insert(newExercise)
                    addedExercises += 1
                }
            }
        }
        
        // Save the context
        do {
            try modelContext.save()
            
            var messages: [String] = []
            if addedModules > 0 {
                messages.append("\(addedModules) module(s)")
            }
            if addedExercises > 0 {
                messages.append("\(addedExercises) exercise(s)")
            }
            
            if !messages.isEmpty {
                generationMessage = "Successfully added " + messages.joined(separator: " and ") + "!"
            } else {
                generationMessage = "All content already exists.\n\(quizModules.count) modules with \(exercises.count) exercises total."
            }
        } catch {
            generationMessage = "Error saving content: \(error.localizedDescription)"
        }
        
        showGenerateAlert = true
    }
}
