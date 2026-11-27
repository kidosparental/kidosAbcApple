//
//  OnboardingView.swift
//  abc
//
//  Created by Ansis Atteka on 12/16/25.
//
//  First-run wizard: state and step routing. The four step screens live in
//  OnboardingView+Steps.swift; default-curriculum creation lives in
//  OnboardingView+ContentGeneration.swift.
//

import SwiftUI
import SwiftData
import FamilyControls
import kidosAbcFmwrk
import AVFoundation

enum CurriculumChoice: String {
    case defaultTyping
    case defaultMultipleChoice
    case custom

    var isDefault: Bool { self != .custom }
}

struct OnboardingView: View {
    @AppStorage("hasCompletedOnboarding") var hasCompletedOnboarding = false
    @AppStorage("selectedLanguageForGuessing") var selectedLanguageForGuessing: String = "en-US"
    @AppStorage("userDifficulty") var userDifficulty: String = "medium"
    @AppStorage("reviewAIModules") var reviewAIModules = true

    @State var currentStep = 1
    @State var questionFormat: QuestionFormat = QuestionFormat(showPicture: true, showSpeaker: false, exerciseTypeRaw: .keyboard)

    // Content generation
    @State var curriculumChoice: CurriculumChoice = .defaultTyping
    @State var isGeneratingContent = false
    @State var showCompletionMessage = false
    @State var completionMessage = ""

    // Screen Time states
    @StateObject var ac: AuthorizationCenter = AuthorizationCenter.shared
    @State var isChildOrIndividualSheet = false
    @State var isPickerPresented = false
    @State var selection = FamilyActivitySelection()
    @State var isErrorAlertPresented = false
    @State var errorMessage = ""

    @Environment(\.dismiss) var dismiss
    @Environment(\.modelContext) var modelContext
    @Query(sort: \QuizModule.order) var quizModules: [QuizModule]
    @Query var exercises: [QuizExercise]

    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [Color(red: 0.11, green: 0.11, blue: 0.12), Color(red: 0.05, green: 0.05, blue: 0.06)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Progress indicator
                HStack(spacing: 8) {
                    ForEach(1...4, id: \.self) { step in
                        Circle()
                            .fill(step <= currentStep ? Color.blue : Color.gray.opacity(0.3))
                            .frame(width: 10, height: 10)
                    }
                }
                .padding(.top, 20)
                .padding(.bottom, 16)

                // Content based on current step
                Group {
                    switch currentStep {
                    case 1:
                        languageSelectionStep
                    case 2:
                        contentGenerationStep
                    case 3:
                        difficultyAndSpeakerStep
                    case 4:
                        screenTimeSetupStep
                    default:
                        EmptyView()
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            }
        }
        .familyActivityPicker(
            isPresented: $isPickerPresented,
            selection: $selection
        )
        .onChange(of: selection) { _, newSelection in
            print("Fun time apps selected:")
            print("- \(newSelection.applicationTokens.count) apps")
            print("- \(newSelection.categoryTokens.count) categories")
            print("- \(newSelection.webDomainTokens.count) websites")
            saveSelection(newSelection)
        }
        .alert("Action Failed", isPresented: $isErrorAlertPresented) {
            Button("OK") { }
        } message: {
            Text(errorMessage)
        }
        .sheet(isPresented: $isChildOrIndividualSheet) {
            ChildOrIndividualView() { member in
                Task {
                    await requestAuthorization(member: member)
                    isChildOrIndividualSheet = false
                }
            }
        }
    }

    func completeOnboarding() {
        hasCompletedOnboarding = true
        dismiss()
    }

    func requestAuthorization(member: FamilyControlsMember) async {
        do {
            try await ac.requestAuthorization(for: member)
        } catch {
            print("Failed to request authorization: \(error)")
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isErrorAlertPresented = true
            }
        }
    }
}

// MARK: - Preview

#Preview {
    OnboardingView()
}
