//
//  MainView.swift
//  abc
//
//  Created by Ansis Atteka on 10/11/25.
//

import SwiftUI
import SwiftData

// Make sure SleepTheme is available (from the previous code snippet).
// If you didn't paste the previous code, let me know!

struct MainView: View {
    // MARK: - Data & Settings
    @Environment(\.modelContext) private var modelContext
    @AppStorage("points") private var points: Int = 0
    @AppStorage("pointsPerCorrectAnswer") private var pointsPerCorrectAnswer: Int = 50
    
    @Query(sort: \QuizModule.order) private var modules: [QuizModule]
    @Query private var exercises: [QuizExercise]

    // MARK: - View State
    @State private var scoreForActivity: Int? = nil
    @State private var activityType = 0
    @State private var currentExercise: QuizExercise? = nil
    @State private var currentModuleIndex: Int = 0
    @State private var childID: UUID = UUID() // Forces view recreation
    @State private var showRewardSheet: Bool = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                // 1. Global Background (Sleep Theme)
                RadialGradient(
                    gradient: Gradient(colors: [SleepTheme.backgroundTop, SleepTheme.backgroundBottom]),
                    center: .center,
                    startRadius: 2,
                    endRadius: 650
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    // 2. Top HUD (Score & Settings)
                    gameHUD
                    
                    Spacer()
                    
                    // 3. Main Activity Stage
                    activityStage

                    Spacer()
                    
                    // 4. Bottom Control Bar (Next/Retry)
                    controlBar
                        .padding(.bottom, 20)
                }
            }
            .onAppear {
                // Only generate if we haven't already (preserves state on tab switch)
                if currentExercise == nil {
                    generateNewActivity()
                }
            }
            .onChange(of: modules) {
                if currentExercise == nil && !modules.isEmpty {
                    generateNewActivity()
                }
            }
            .sheet(isPresented: $showRewardSheet) {
                RewardView()
            }
        }
    }
}

// MARK: - Subviews
extension MainView {
    
    // The Top Bar
    var gameHUD: some View {
        HStack {
            // Points / Wallet Button
            Button(action: { showRewardSheet = true }) {
                HStack(spacing: 8) {
                    Image(systemName: "star.fill")
                        .foregroundStyle(.yellow)
                    Text("\(points)")
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .foregroundStyle(SleepTheme.textPrimary)
                        .monospacedDigit()
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 16)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
                .shadow(radius: 5)
            }

            Spacer()
            
            // Module Progress Indicator
            if !modules.isEmpty, let currentModule = currentModule {
                VStack(spacing: 2) {
                    Text(currentModule.title)
                        .font(.caption2)
                        .foregroundStyle(SleepTheme.textSecondary)
                    Text("Module \(currentModuleIndex + 1)/\(modules.count)")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(SleepTheme.textPrimary)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 12)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
            }
            
            Spacer()
            
            // Settings Gear (Protected)
            ProtectedLink {
                Image(systemName: "gearshape.fill")
                    .font(.title2)
                    .foregroundStyle(SleepTheme.textSecondary)
                    .padding(10)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            } destination: {
                SettingsView()
            }
        }
        .padding()
    }
    
    // The Center Area
    var activityStage: some View {
        VStack(spacing: 0) {
            ZStack {
                if let exercise = currentExercise {
                    // Show the appropriate activity based on exercise type
                    Group {
                        switch exercise.exerciseType {
                        case .keyboard:
                            KeyboardTypingView(exercise: exercise) { score in
                                handleActivityCompletion(score: score)
                            }
                        case .dragAndDrop:
                            DragAndDropTypingView(exercise: exercise) { score in
                                handleActivityCompletion(score: score)
                            }
                        }
                    }
                    .id(childID) // Force redraw when ID changes
                    
                } else {
                    // Empty State
                    VStack(spacing: 15) {
                        if modules.isEmpty {
                            Image(systemName: "books.vertical.fill")
                                .font(.system(size: 50))
                                .foregroundStyle(SleepTheme.textSecondary)
                            Text("No exercises ready yet.")
                                .font(.headline)
                                .foregroundStyle(SleepTheme.textPrimary)
                            Text("Add some exercises in Settings.")
                                .font(.caption)
                                .foregroundStyle(SleepTheme.textSecondary)
                        } else if currentModuleIndex >= modules.count {
                            // All modules completed!
                            Image(systemName: "star.circle.fill")
                                .font(.system(size: 60))
                                .foregroundStyle(.yellow)
                            Text("All Modules Completed! 🎉")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundStyle(SleepTheme.textPrimary)
                            Text("You've finished all \(modules.count) modules!")
                                .font(.caption)
                                .foregroundStyle(SleepTheme.textSecondary)
                            
                            Button {
                                resetProgress()
                            } label: {
                                Text("Start Over")
                                    .font(.headline)
                                    .foregroundColor(.white)
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 24)
                                    .background(Color.blue)
                                    .clipShape(Capsule())
                            }
                            .padding(.top, 8)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 50))
                                .foregroundStyle(.green)
                            Text("Module Complete!")
                                .font(.headline)
                                .foregroundStyle(SleepTheme.textPrimary)
                            if let module = currentModule {
                                Text("\(module.title)")
                                    .font(.title3)
                                    .fontWeight(.bold)
                                    .foregroundStyle(SleepTheme.textPrimary)
                            }
                        }
                    }
                    .padding(40)
                    .background(.ultraThinMaterial)
                    .cornerRadius(20)
                }
            }
            .frame(maxWidth: .infinity)
            
            // Module Progress Bar
            if let module = currentModule, currentExercise != nil {
                moduleProgressBar(for: module)
                    .padding(.horizontal)
                    .padding(.top, 8)
            }
        }
        .padding(.horizontal)
    }
    
    // Module Progress Bar
    func moduleProgressBar(for module: QuizModule) -> some View {
        let completed = module.exercises.filter { isExerciseCompleted($0) }.count
        let total = module.exercises.count
        let progress = total > 0 ? Double(completed) / Double(total) : 0
        
        return VStack(spacing: 6) {
            HStack {
                Text("Module Progress")
                    .font(.caption2)
                    .foregroundStyle(SleepTheme.textSecondary)
                Spacer()
                Text("\(completed)/\(total)")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundStyle(SleepTheme.textPrimary)
            }
            
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Background
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.2))
                    
                    // Progress
                    RoundedRectangle(cornerRadius: 4)
                        .fill(
                            LinearGradient(
                                colors: [Color.green, Color.green.opacity(0.8)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geometry.size.width * progress)
                }
            }
            .frame(height: 8)
        }
        .padding(12)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    // The Bottom Bar
        var controlBar: some View {
            HStack {
                if let score = scoreForActivity {
                    if score == 0 {
                        // RETRY Button
                        actionButton(
                            icon: "arrow.counterclockwise",
                            color: .orange,
                            label: "Try Again"
                        ) {
                            // Just reset the ID, don't change the word
                            childID = UUID()
                            scoreForActivity = nil
                        }
                    } else {
                        // NEXT Button
                        actionButton(
                            icon: "play.fill",
                            color: .green,
                            label: "Next Exercise"
                        ) {
                            generateNewActivity()
                        }
                    }
                } else {
                    // INVISIBLE PLACEHOLDER
                    // We render the button but hide it. This reserves the exact
                    // pixel height of the button so the layout doesn't jump
                    // when the real button appears.
                    actionButton(
                        icon: "play.fill",
                        color: .green,
                        label: "Next Exercise"
                    ) { }
                    .hidden() // Makes it invisible
                    .allowsHitTesting(false) // Ensures it cannot be clicked
                }
            }
            .animation(.spring(), value: scoreForActivity)
            .padding(.horizontal)
        }
    
    // Helper for consistent buttons
    func actionButton(icon: String, color: Color, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(label)
                    .fontWeight(.bold)
                Image(systemName: icon)
            }
            .font(.title3)
            .foregroundColor(.white)
            .padding(.vertical, 15)
            .padding(.horizontal, 30)
            .background(
                LinearGradient(colors: [color, color.opacity(0.8)], startPoint: .top, endPoint: .bottom)
            )
            .clipShape(Capsule())
            .shadow(color: color.opacity(0.4), radius: 10, x: 0, y: 5)
        }
        .transition(.scale.combined(with: .opacity))
    }
}

// MARK: - Logic
extension MainView {
    
    func handleActivityCompletion(score: Int) {
        scoreForActivity = score
        
        // Record the attempt in the exercise
        if let exercise = currentExercise {
            if score > 0 {
                exercise.recordCorrectAttempt()
                // Success Sound or Haptic could go here
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)
                points += pointsPerCorrectAnswer
            } else {
                exercise.recordIncorrectAttempt()
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.error)
            }
        }
    }

    func generateNewActivity() {
        // Find the current module we should be working on
        guard !modules.isEmpty else {
            currentExercise = nil
            return
        }
        
        // Find the first incomplete module
        var foundModule = false
        for (index, module) in modules.enumerated() {
            if hasIncompleteExercises(in: module) {
                currentModuleIndex = index
                foundModule = true
                break
            }
        }
        
        // If no incomplete modules found, we've completed everything
        if !foundModule {
            currentModuleIndex = modules.count
            currentExercise = nil
            return
        }
        
        // Get the current module
        guard currentModuleIndex < modules.count else {
            currentExercise = nil
            return
        }
        
        let currentModule = modules[currentModuleIndex]
        
        // Get incomplete exercises from current module
        let incompleteExercises = currentModule.exercises.filter { !isExerciseCompleted($0) }
        
        // Select a random incomplete exercise
        if let exercise = incompleteExercises.randomElement() {
            withAnimation {
                scoreForActivity = nil
                currentExercise = exercise
                childID = UUID()
            }
        } else {
            // No incomplete exercises in current module, this shouldn't happen
            // but handle it gracefully
            currentExercise = nil
        }
    }
    
    // Helper to check if a module has incomplete exercises
    private func hasIncompleteExercises(in module: QuizModule) -> Bool {
        return module.exercises.contains { !isExerciseCompleted($0) }
    }
    
    // Helper to check if an exercise is completed
    // An exercise is considered complete when it has at least one correct attempt
    private func isExerciseCompleted(_ exercise: QuizExercise) -> Bool {
        return exercise.correctAttempts > 0
    }
    
    // Computed property to get current module
    private var currentModule: QuizModule? {
        guard currentModuleIndex < modules.count else { return nil }
        return modules[currentModuleIndex]
    }
    
    // Reset progress to start over
    private func resetProgress() {
        for exercise in exercises {
            exercise.correctAttempts = 0
            exercise.incorrectAttempts = 0
        }
        currentModuleIndex = 0
        generateNewActivity()
    }
}

// MARK: - Preview
#Preview {
    // Note: This preview might crash if you don't set up the ModelContainer
    // inside the preview, but the UI structure will be visible.
    MainView()
}
