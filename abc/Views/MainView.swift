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
    @AppStorage("points") private var points: Int = 0
    @AppStorage("pointsPerCorrectAnswer") private var pointsPerCorrectAnswer: Int = 50
    
    @Environment(\.modelContext) private var modelContext
    @Query private var words: [Word]

    // MARK: - View State
    @State private var scoreForActivity: Int? = nil
    @State private var activityType = 0
    @State private var wordToType: Word? = nil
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
                preloadImages()
                // Only generate if we haven't already (preserves state on tab switch)
                if wordToType == nil {
                    generateNewActivity()
                }
            }
            .onChange(of: words) {
                if wordToType == nil && !words.isEmpty {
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
        ZStack {
            if let w = wordToType {
                // The Activity
                ChildTypingActivityView(word: w) { score in
                    handleActivityCompletion(score: score)
                }
                .id(childID) // Force redraw when ID changes
                
            } else {
                // Empty State
                VStack(spacing: 15) {
                    Image(systemName: "books.vertical.fill")
                        .font(.system(size: 50))
                        .foregroundStyle(SleepTheme.textSecondary)
                    Text("No words ready yet.")
                        .font(.headline)
                        .foregroundStyle(SleepTheme.textPrimary)
                    Text("Add some words in Settings.")
                        .font(.caption)
                        .foregroundStyle(SleepTheme.textSecondary)
                }
                .padding(40)
                .background(.ultraThinMaterial)
                .cornerRadius(20)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal)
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
                            label: "Next Word"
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
                        label: "Next Word"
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
        if score > 0 {
            // Success Sound or Haptic could go here
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            points += pointsPerCorrectAnswer
        } else {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.error)
        }
    }

    func generateNewActivity() {
        if let word = words.randomElement() {
            withAnimation {
                scoreForActivity = nil
                wordToType = word
                childID = UUID()
            }
        }
    }

    func preloadImages() {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "didPreloadImages") { return }
        
        print("Preloading images...")
        let imagesToLoad = ["cow", "car", "dog", "cat", "hat", "tree", "sun", "bus", "pig", "cup"]
        
        for imageName in imagesToLoad {
            guard let url = Bundle.main.url(forResource: imageName, withExtension: "jpeg") else { continue }
            
            do {
                let imageData = try Data(contentsOf: url)
                let newWord = Word(word: imageName)
                newWord.imageData = imageData
                modelContext.insert(newWord)
            } catch {
                print("Error loading \(imageName): \(error)")
            }
        }

        defaults.set(true, forKey: "didPreloadImages")
    }
}

// MARK: - Preview
#Preview {
    // Note: This preview might crash if you don't set up the ModelContainer
    // inside the preview, but the UI structure will be visible.
    MainView()
}
