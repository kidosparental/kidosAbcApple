//
//  WordToPictureView.swift
//  abc
//
//  Hard difficulty: see a word as text, pick the matching picture from 4 options.
//

import SwiftUI
import AudioToolbox

struct WordToPictureView: View {
    @Bindable var exercise: QuizExercise
    var finishCB: (ActivityOutcome) -> Void
    /// Wrong picture taps on this word, reported to the adaptive engine.
    @State private var wrongTaps = 0

    @AppStorage("pointsPerCorrectAnswer") private var pointsPerCorrectAnswer: Int = 50

    @State private var shakeIndex: Int? = nil
    @State private var isLocked = false
    @State private var displayedOptions: [String] = []

    private var options: [String] {
        displayedOptions
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if geo.size.width > geo.size.height {
                    landscapeLayout
                } else {
                    portraitLayout
                }
            }
            .onAppear {
                if displayedOptions.isEmpty {
                    displayedOptions = exercise.options ?? []
                }
            }
        }
    }

    private var portraitLayout: some View {
        VStack(spacing: 24) {
            Spacer()
            wordCard
            Text("Tap the picture that matches")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.85))
            pictureGrid
            Spacer()
        }
        .padding()
    }

    private var landscapeLayout: some View {
        HStack(spacing: 20) {
            VStack(spacing: 16) {
                Spacer()
                wordCard
                Text("Tap the picture\nthat matches")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                Spacer()
            }
            .frame(maxWidth: .infinity)

            VStack {
                Spacer()
                pictureGrid
                Spacer()
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
    }

    private var wordCard: some View {
        Text((exercise.answer ?? "").uppercased())
            .font(.system(size: 56, weight: .bold, design: .rounded))
            // Long words can't wrap (single word) — scale down instead of
            // truncating to "..." so the child always sees every letter.
            .lineLimit(1)
            .minimumScaleFactor(0.25)
            .foregroundStyle(
                LinearGradient(
                    colors: [Color(hex: "FFCC80"), Color(hex: "FFB74D")],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(hex: "4E342E").opacity(0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(Color(hex: "A1887F").opacity(0.6), lineWidth: 2)
            )
            .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
    }

    private var pictureGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
            ForEach(Array(options.enumerated()), id: \.element) { idx, asset in
                Button {
                    handleSelection(asset, at: idx)
                } label: {
                    pictureCard(asset: asset)
                        .offset(x: shakeIndex == idx ? 10 : 0)
                }
                .buttonStyle(.plain)
                .disabled(isLocked)
            }
        }
        .padding(.horizontal, 24)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: displayedOptions)
    }

    private func pictureCard(asset: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white)
            if let emoji = EmojiVocabulary.emoji(fromPicture: asset) {
                // "emoji:🦊" sentinel option — render the emoji as the picture.
                Text(emoji)
                    .font(.system(size: 80))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(10)
            } else {
                Image(asset)
                    .resizable()
                    .scaledToFit()
                    .padding(10)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 140)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color(hex: "A1887F").opacity(0.6), lineWidth: 2)
        )
        .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4)
    }

    private func handleSelection(_ asset: String, at index: Int) {
        guard !isLocked else { return }

        if asset == exercise.questionAssetImg {
            finishCB(ActivityOutcome(score: pointsPerCorrectAnswer, wrongAttempts: wrongTaps))
        } else {
            wrongTaps += 1
            isLocked = true

            // Buzz: error haptic + system vibrate
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)

            withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                shakeIndex = index
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                    shakeIndex = nil
                }
            }

            // Reshuffle the picture choices so the previously-tapped tile
            // moves and the child has to look again.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                var shuffled = displayedOptions.shuffled()
                if shuffled == displayedOptions, shuffled.count > 1 {
                    shuffled.swapAt(0, shuffled.count - 1)
                }
                displayedOptions = shuffled
            }

            // Lock taps for ~1 second so they can't mash through wrong answers.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                isLocked = false
            }
        }
    }
}
