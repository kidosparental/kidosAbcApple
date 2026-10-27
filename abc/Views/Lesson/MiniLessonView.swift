//
//  MiniLessonView.swift
//  abc
//
//  Full-screen guided mini-lesson for a stuck word: hear the word, tap each
//  glowing letter as it's spoken, hear it slowly, celebrate. Zero reading,
//  zero failure states — a wrong tap simply does nothing, and the lesson
//  only ever moves forward.
//

import SwiftUI

struct MiniLessonView: View {
    let exercise: QuizExercise
    /// Called when the lesson finishes (celebrate → Done) or the parent
    /// closes it early. The presenter dismisses and decides what plays next.
    var onFinish: () -> Void

    @State private var speech = SpeechPlayer()
    /// Letters the child has already tapped through.
    @State private var completedCount = 0
    /// The letter currently glowing (spoken + awaiting its tap).
    @State private var highlightedIndex: Int? = nil
    /// Set while the script is suspended waiting for a tap on this index.
    @State private var awaitingTapIndex: Int? = nil
    @State private var tapContinuation: CheckedContinuation<Void, Never>? = nil
    @State private var pictureVisible = false
    @State private var showCelebrate = false
    @State private var celebrateScale: CGFloat = 0.6

    private var word: String {
        (exercise.answer ?? "").uppercased()
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "3E2723"), Color(hex: "1B0000")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                // Parent escape hatch — the kid flow never needs it.
                HStack {
                    Button(action: finish) {
                        Image(systemName: "xmark")
                            .font(.title3)
                            .foregroundStyle(SleepTheme.textSecondary)
                            .frame(width: 20, height: 20)
                            .padding(10)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                    Spacer()
                }
                .padding(.horizontal)

                Spacer()

                if exercise.questionAssetImg != nil {
                    KidosImage(exercise: exercise, questionFormat: exercise.questionFormat)
                        .frame(maxHeight: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
                        .opacity(pictureVisible ? 1 : 0)
                        .padding(.horizontal)
                }

                letterTiles

                Spacer()
                Spacer()
            }

            if showCelebrate {
                celebrationOverlay
            }
        }
        .task { await runLesson() }
        .onDisappear {
            speech.stop()
            resumeTap()
        }
    }

    // MARK: - Letter tiles

    private var letterTiles: some View {
        HStack(spacing: 10) {
            ForEach(Array(word.enumerated()), id: \.offset) { index, letter in
                letterTile(letter, at: index)
            }
        }
        .padding(.horizontal)
    }

    private func letterTile(_ letter: Character, at index: Int) -> some View {
        let isCompleted = index < completedCount
        let isTarget = index == highlightedIndex

        return Button {
            guard index == awaitingTapIndex else { return }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            resumeTap()
        } label: {
            Text(String(letter))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .opacity(isCompleted || isTarget ? 1 : 0.35)
                .frame(width: 54, height: 66)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isCompleted ? Color.green.opacity(0.35) : Color.white.opacity(0.08))
                )
                .overlay {
                    if isTarget {
                        TeachingGlowBorder(cornerRadius: 12)
                    } else {
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.15), lineWidth: 2)
                    }
                }
        }
        .buttonStyle(.plain)
        .scaleEffect(isTarget ? 1.08 : 1.0)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: highlightedIndex)
        .animation(.easeOut(duration: 0.25), value: completedCount)
    }

    // MARK: - Celebration

    private var celebrationOverlay: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()

            VStack(spacing: 24) {
                Text("🎉")
                    .font(.system(size: 90))
                Text(word)
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .foregroundStyle(.yellow)
                Button(action: finish) {
                    HStack {
                        Text("Done")
                            .fontWeight(.bold)
                        Image(systemName: "play.fill")
                    }
                    .font(.title3)
                    .foregroundColor(.white)
                    .padding(.vertical, 15)
                    .padding(.horizontal, 36)
                    .background(
                        LinearGradient(colors: [.green, .green.opacity(0.8)], startPoint: .top, endPoint: .bottom)
                    )
                    .clipShape(Capsule())
                    .shadow(color: .green.opacity(0.5), radius: 12, x: 0, y: 5)
                }
            }
            .scaleEffect(celebrateScale)
            .onAppear {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) {
                    celebrateScale = 1.0
                }
            }
        }
        .transition(.opacity)
    }

    // MARK: - Script runner

    private func runLesson() async {
        guard !word.isEmpty else {
            finish()
            return
        }
        let steps = await makeScript()
        let language = exercise.languageCode

        for step in steps {
            if Task.isCancelled { return }
            switch step {
            case .showPicture:
                withAnimation(.easeIn(duration: 0.4)) { pictureVisible = true }
            case .speak(let text):
                await speech.speak(text.lowercased(), languageCode: language)
            case .speakLetter(let letter):
                await speech.speak(String(letter).lowercased(), languageCode: language)
            case .highlightLetter(let index):
                highlightedIndex = index
            case .tapLetterPrompt(let index):
                awaitingTapIndex = index
                await withCheckedContinuation { tapContinuation = $0 }
                awaitingTapIndex = nil
                completedCount = max(completedCount, index + 1)
                highlightedIndex = nil
            case .speakWordSlowly:
                await speech.speak(word.lowercased(), languageCode: language, rate: 0.25)
            case .pause(let seconds):
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            case .celebrate:
                withAnimation(.easeOut(duration: 0.3)) { showCelebrate = true }
                await speech.speak(word.lowercased(), languageCode: language)
            }
        }
        // The celebration overlay's Done button hands control back; a script
        // that somehow lacked one (fallback always has it) finishes here.
        if !showCelebrate { finish() }
    }

    /// AI-personalized script when Apple Intelligence is available and fast
    /// enough; the deterministic fallback otherwise. Never blocks the kid.
    private func makeScript() async -> [LessonStep] {
        let hasPicture = exercise.questionAssetImg != nil
#if canImport(FoundationModels)
        if #available(iOS 26.0, *),
           let generated = await LessonGenerator.script(
               for: word,
               languageCode: exercise.languageCode,
               hasPicture: hasPicture
           ) {
            return generated
        }
#endif
        return LessonScript.fallbackScript(for: word, hasPicture: hasPicture)
    }

    /// Resumes the suspended tap prompt exactly once — nil-first so a stray
    /// second call (tile tap racing dismissal) is a no-op.
    private func resumeTap() {
        let cont = tapContinuation
        tapContinuation = nil
        cont?.resume()
    }

    private func finish() {
        speech.stop()
        onFinish()
    }
}

/// The pulsing yellow teaching glow used by the typing activities' letter
/// slots, extracted as a standalone border for the lesson tiles.
struct TeachingGlowBorder: View {
    var cornerRadius: CGFloat
    @State private var glow = false

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .stroke(Color(hex: "FFD54F"), lineWidth: 4)
            .shadow(color: Color(hex: "FFD54F").opacity(0.9), radius: glow ? 12 : 4)
            .opacity(glow ? 1.0 : 0.5)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                    glow = true
                }
            }
    }
}
