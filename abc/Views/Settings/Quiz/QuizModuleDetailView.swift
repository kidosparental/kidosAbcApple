//
//  QuizModuleDetailView.swift
//  abc
//
//  A module's detail screen: practice entry point, info, stats, and the
//  exercise list with add/quick-add/edit/lesson actions.
//

import SwiftUI
import SwiftData

struct QuizModuleDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var module: QuizModule
    @State private var showAddExercise = false
    @State private var showQuickAdd = false
    @State private var exerciseToEdit: QuizExercise?
    @State private var practiceThisSet = false
    @State private var lessonExercise: QuizExercise?

    var body: some View {
        List {
            Section {
                Button {
                    practiceThisSet = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "play.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.green)
                        Text("Practice this set")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
                .disabled(module.exercises.isEmpty)
            }

            Section {
                TextField("Module Title", text: $module.title)
                Toggle("Include in Lessons", isOn: $module.includeInLessons)
            } header: {
                Text("Module Info")
            } footer: {
                Text("When off, this module is kept here and playable with Practice this set, but the main game won't serve its words.")
            }

            // Statistics Section
            if module.totalAttempts > 0 {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Success Rate")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("\(module.successPercentage)%")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundStyle(.green)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 4) {
                            Text("Total Attempts")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("\(module.totalAttempts)")
                                .font(.title2)
                                .fontWeight(.bold)
                        }
                    }
                    .padding(.vertical, 4)

                    HStack {
                        Label("\(module.totalCorrectAttempts)", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)

                        Spacer()

                        Label("\(module.totalIncorrectAttempts)", systemImage: "xmark.circle.fill")
                            .foregroundStyle(.red)
                    }
                    .font(.subheadline)

                    HStack {
                        Text("Exercises Attempted")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(module.exercisesWithAttempts) / \(module.exercises.count)")
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                } header: {
                    Text("Statistics")
                }
            }

            Section {
                ForEach(module.exercises) { exercise in
                    Button {
                        exerciseToEdit = exercise
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label(exercise.questionFormat.exerciseTypeRaw.rawValue, systemImage: exercise.questionFormat.exerciseTypeRaw.icon)
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(.blue.opacity(0.2))
                                    .clipShape(Capsule())
                                Spacer()
                                Image(systemName: "square.and.pencil")
                                    .foregroundStyle(.secondary)
                            }

                            if let questionAsset = exercise.questionAssetImg {
                                // Try to display the image
                                if let image = ExerciseImageStore.loadImage(from: questionAsset) {
                                    image
                                        .resizable()
                                        .scaledToFit()
                                        .frame(maxHeight: 150)
                                        .cornerRadius(8)
                                } else {
                                    Label(questionAsset, systemImage: "photo")
                                        .font(.subheadline)
                                }
                            } else {
                                Text("No question image")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            if let answer = exercise.answer {
                                Text("Answer: \(answer)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            // Statistics
                            if exercise.totalAttempts > 0 {
                                HStack(spacing: 12) {
                                    Label("\(exercise.correctAttempts)", systemImage: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                        .font(.caption)

                                    Label("\(exercise.incorrectAttempts)", systemImage: "xmark.circle.fill")
                                        .foregroundStyle(.red)
                                        .font(.caption)

                                    Spacer()

                                    Text("\(exercise.successPercentage)%")
                                        .font(.caption)
                                        .fontWeight(.bold)
                                        .foregroundStyle(exercise.successRate >= 0.7 ? .green : exercise.successRate >= 0.5 ? .orange : .red)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(
                                            (exercise.successRate >= 0.7 ? Color.green : exercise.successRate >= 0.5 ? Color.orange : Color.red).opacity(0.2)
                                        )
                                        .clipShape(Capsule())
                                }
                            }

                            // Struggling spelling words get a guided
                            // mini-lesson a parent can start on demand.
                            if canPlayLesson(exercise) {
                                Button {
                                    lessonExercise = exercise
                                } label: {
                                    Label("Play lesson", systemImage: "graduationcap.fill")
                                        .font(.caption.weight(.semibold))
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .tint(.purple)
                            }
                        }
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // Make the whole row tappable — a plain button in a List
                        // only hit-tests opaque content without this.
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .onDelete(perform: deleteExercises)

                Button {
                    showAddExercise = true
                } label: {
                    Label("Add Exercise", systemImage: "plus.circle.fill")
                }

                Button {
                    showQuickAdd = true
                } label: {
                    Label("Quick Add Words", systemImage: "text.badge.plus")
                }
            } header: {
                Text("Exercises")
            }
        }
        .navigationTitle(module.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            EditButton()
        }
        .sheet(isPresented: $showAddExercise) {
            AddExerciseView(module: module)
        }
        .sheet(isPresented: $showQuickAdd) {
            QuickAddWordsView(module: module)
        }
        .sheet(item: $exerciseToEdit) { exercise in
            EditExerciseView(exercise: exercise)
        }
        .fullScreenCover(isPresented: $practiceThisSet) {
            MainView(restrictedModule: module) {
                practiceThisSet = false
            }
        }
        .fullScreenCover(item: $lessonExercise) { exercise in
            MiniLessonView(exercise: exercise) {
                lessonExercise = nil
            }
        }
    }

    /// Lessons exist for spelling words the child is stuck on: teaching has
    /// fired for the word, or it succeeds less than half the time.
    private func canPlayLesson(_ exercise: QuizExercise) -> Bool {
        let type = exercise.questionFormat.exerciseTypeRaw
        guard type == .keyboard || type == .dragAndDrop,
              let answer = exercise.answer, answer.count > 1 else { return false }
        return exercise.teachingCount > 0
            || (exercise.totalAttempts > 0 && exercise.successRate < 0.5)
    }

    private func deleteExercises(at offsets: IndexSet) {
        for index in offsets {
            let exercise = module.exercises[index]
            modelContext.delete(exercise)
        }
    }
}
