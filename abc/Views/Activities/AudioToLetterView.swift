//
//  AudioToLetterView.swift
//  abc
//
//  Easy difficulty: hear a letter, pick it from 4 multiple choice options.
//

import SwiftUI
import AVFoundation

struct AudioToLetterView: View {
    @Bindable var exercise: QuizExercise
    var finishCB: (Int) -> Void

    @State private var speechSynthesizer = AVSpeechSynthesizer()
    @State private var showSuccess = false
    @State private var shakeIndex: Int? = nil
    @State private var hasAutoSpoken = false

    private var options: [String] {
        exercise.options ?? []
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if geo.size.width > geo.size.height {
                    landscapeLayout
                } else {
                    portraitLayout
                }

                if showSuccess {
                    SuccessOverlay()
                }
            }
            .onAppear {
                guard !hasAutoSpoken else { return }
                hasAutoSpoken = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    speakLetter()
                }
            }
        }
    }

    private var portraitLayout: some View {
        VStack(spacing: 32) {
            Spacer()
            speakerButton
            Text("Tap the speaker, then pick the letter")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            letterGrid
            Spacer()
        }
        .padding()
    }

    private var landscapeLayout: some View {
        HStack(spacing: 20) {
            VStack(spacing: 16) {
                Spacer()
                speakerButton
                Text("Tap the speaker, then\npick the letter")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                Spacer()
            }
            .frame(maxWidth: .infinity)

            VStack {
                Spacer()
                letterGrid
                Spacer()
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
    }

    private var speakerButton: some View {
        Button(action: speakLetter) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "FFCC80"), Color(hex: "FFB74D")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 160, height: 160)
                Circle()
                    .strokeBorder(Color(hex: "FF9800").opacity(0.6), lineWidth: 4)
                    .frame(width: 160, height: 160)
                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(hex: "3E2723"), Color(hex: "5D4037")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
            .shadow(color: .black.opacity(0.4), radius: 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
    }

    private var letterGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
            ForEach(Array(options.enumerated()), id: \.offset) { idx, letter in
                Button {
                    handleSelection(letter, at: idx)
                } label: {
                    Text(letter)
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(hex: "FFCC80"), Color(hex: "FFB74D")],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(maxWidth: .infinity)
                        .frame(height: 110)
                        .background(
                            RoundedRectangle(cornerRadius: 20)
                                .fill(Color(hex: "4E342E").opacity(0.6))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .strokeBorder(Color(hex: "A1887F").opacity(0.6), lineWidth: 2)
                        )
                        .offset(x: shakeIndex == idx ? 10 : 0)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24)
    }

    private func speakLetter() {
        guard let answer = exercise.answer else { return }
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
        // Speak the letter in lowercase so AVSpeechSynthesizer says "s" instead of "Capital S"
        let utterance = AVSpeechUtterance(string: answer.lowercased())
        let language = exercise.languageCode ?? "en-US"
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = 0.4
        utterance.pitchMultiplier = 1.1
        utterance.volume = 1.0
        speechSynthesizer.speak(utterance)

        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    private func handleSelection(_ letter: String, at index: Int) {
        if letter == exercise.answer {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                showSuccess = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                finishCB(100)
            }
        } else {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.error)
            withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                shakeIndex = index
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                    shakeIndex = nil
                }
            }
        }
    }
}
