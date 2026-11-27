//
//  TypingAssist.swift
//  abc
//
//  The hint + teaching system shared by the two spelling inputs
//  (KeyboardTypingView and DragAndDropTypingView). The views keep only
//  their input mechanics; everything about hints, teaching escalation,
//  reward math, and assist speech lives here.
//

import SwiftUI
import AVFoundation

// MARK: - Tuning

/// Central tuning knobs for the hint + teaching systems. All of the
/// "magic numbers" for the reward economics live here so they can be
/// tuned in one place.
enum TypingAssistConfig {
    /// Guided teaching mode starts automatically after this many wrong attempts
    /// on the same word.
    static let teachAfterWrongAttempts = 5

    /// A solved word always earns at least this much, even after many hints.
    /// Set to 0 to allow a fully-hinted word to earn nothing.
    static let minEarnedPoints = 1

    /// Extra points removed from the child's *banked* balance on every hint
    /// press — on top of halving the word's reward. This is the "punish
    /// constant use" dial: raise it so hint-spamming drains saved points
    /// immediately instead of only shrinking a reward that bottoms out at
    /// `minEarnedPoints`. Defaults to 0 so shipped behavior matches the plain
    /// "halve the reward" model until you decide to tune it.
    static let bankPenaltyPerHint = 0

    /// Points a word is worth after `hints` reveals, given a `base` reward.
    /// Each hint halves the remaining value (integer math — no decimals).
    static func earnedPoints(base: Int, hints: Int) -> Int {
        let halved = hints >= Int.bitWidth ? 0 : base >> hints
        return max(minEarnedPoints, halved)
    }
}

// MARK: - Shared state machine

/// Per-word hint/teaching state, held as `@State` by each typing view.
struct TypingAssist {
    private(set) var targetWord = ""
    private var languageCode = "en-US"

    /// Letters revealed as ghosts (left-to-right, display only). Resets per word.
    private(set) var revealedHints = 0
    /// Hint-button presses — this is what halves the points. Kept separate
    /// from `revealedHints` so skipping past letters the child already got
    /// right doesn't multi-halve the reward.
    private(set) var hintPresses = 0
    /// Once `wrongAttempts` crosses the threshold, guided teaching takes over.
    var isTeaching = false
    var wrongAttempts = 0
    /// Auto-plays the word once when the exercise appears (like Easy mode).
    private var hasAutoSpoken = false

    /// Speaks hint/teaching letters and the auto-played word.
    private let synthesizer = AVSpeechSynthesizer()

    /// Call once per word from the view's `setupGame()`.
    mutating func start(word: String, languageCode: String?) {
        targetWord = word
        self.languageCode = languageCode ?? "en-US"
        revealedHints = 0
        hintPresses = 0
        isTeaching = false
        wrongAttempts = 0
    }

    // MARK: Hints

    var canRevealHint: Bool { revealedHints < targetWord.count }

    /// The dimmed "ghost" letter to show in an as-yet-unfilled slot: revealed
    /// hint letters (left-to-right), plus every letter while teaching.
    func ghostLetter(at index: Int) -> String? {
        guard index < targetWord.count else { return nil }
        guard isTeaching || index < revealedHints else { return nil }
        return String(letter(at: index))
    }

    /// Reveal the next letter the child doesn't have yet — never re-reveals
    /// something they already got right. The caller trims its own input/board
    /// back to the correct prefix first and passes that prefix's length.
    mutating func revealHint(correctPrefixLength keep: Int, bankedPoints: inout Int) {
        guard canRevealHint else { return }
        revealedHints = min(targetWord.count, max(revealedHints, keep) + 1)
        hintPresses += 1

        // Optional "constant punishment" dial: drain banked points per press.
        if TypingAssistConfig.bankPenaltyPerHint > 0 {
            bankedPoints = max(0, bankedPoints - TypingAssistConfig.bankPenaltyPerHint)
        }

        speakLetter(letter(at: revealedHints - 1))
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    // MARK: Teaching

    enum TeachingEscalation {
        /// Second escalation on this word — a full-screen mini-lesson was
        /// requested instead; the view should stop cleanly (no finishCB).
        case lessonSuggested
        /// Inline guided teaching started; the view should reset its board.
        case teachingStarted
    }

    /// Call when wrong attempts cross the threshold (and `!isTeaching`).
    mutating func escalateTeaching(for exercise: QuizExercise) -> TeachingEscalation {
        exercise.teachingCount += 1
        // Second escalation on this word: inline teaching didn't stick last
        // time, so hand off to the mini-lesson instead of ghosting the word
        // again.
        if exercise.teachingCount >= 2 {
            stopSpeech()
            NotificationCenter.default.post(name: .lessonSuggested, object: exercise)
            return .lessonSuggested
        }
        isTeaching = true
        // Let the HUD hide its hint button for the rest of this word.
        NotificationCenter.default.post(name: .teachingDidStart, object: nil)
        // Teaching reveals the whole word, so this word earns the floor amount.
        revealedHints = targetWord.count
        hintPresses = max(hintPresses, Int.bitWidth)
        // Nudge the first letter.
        if let first = targetWord.first { speakLetter(first) }
        return .teachingStarted
    }

    /// Records a completed wrong attempt; true means it's time to escalate
    /// into guided teaching.
    mutating func registerWrongAttempt(on exercise: QuizExercise) -> Bool {
        wrongAttempts += 1
        exercise.recordIncorrectAttempt()
        return wrongAttempts >= TypingAssistConfig.teachAfterWrongAttempts
    }

    // MARK: Outcome

    /// The solved word's outcome, with the reward reduced by hints used.
    func outcome(basePoints: Int) -> ActivityOutcome {
        ActivityOutcome(
            score: TypingAssistConfig.earnedPoints(base: basePoints, hints: hintPresses),
            hintPresses: hintPresses,
            wrongAttempts: wrongAttempts,
            usedTeaching: isTeaching
        )
    }

    // MARK: Speech

    func letter(at index: Int) -> Character {
        targetWord[targetWord.index(targetWord.startIndex, offsetBy: index)]
    }

    func speakLetter(_ char: Character) {
        Self.speak(String(char).lowercased(), with: synthesizer, language: languageCode)
    }

    /// Speak the whole word once when a new exercise appears, like Easy mode's
    /// auto-play. `enabled` is the Show Speaker Button setting, so parents who
    /// hide the speaker (to make spelling harder) don't get the word read aloud.
    mutating func autoSpeakWordOnce(enabled: Bool) {
        guard enabled, !hasAutoSpoken, !targetWord.isEmpty else { return }
        hasAutoSpoken = true
        let word = targetWord.lowercased()
        let synthesizer = synthesizer
        let language = languageCode
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            Self.speak(word, with: synthesizer, language: language)
        }
    }

    func stopSpeech() {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
    }

    private static func speak(_ text: String, with synthesizer: AVSpeechSynthesizer, language: String) {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = 0.4
        utterance.pitchMultiplier = 1.1
        utterance.volume = 1.0
        synthesizer.speak(utterance)
    }

    // MARK: Shake

    /// The wrong-answer shake both views play: ±10pt with a springy snap.
    /// The caller owns the animated offset and applies it via the closure.
    static func shake(_ apply: @escaping (CGFloat) -> Void) {
        withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
            apply(10)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                apply(-10)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                apply(0)
            }
        }
    }
}

// MARK: - Shared views

/// "Let's spell it together" pill overlaid at the top of both typing views
/// while guided teaching is active.
struct TeachingBanner: View {
    var isTeaching: Bool

    var body: some View {
        if isTeaching {
            Label("Let's spell it together — tap the glowing letter.", systemImage: "hand.point.up.left.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(hex: "FFE0B2"))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color(hex: "4E342E").opacity(0.7)))
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

extension View {
    /// The confirmation both typing views show before spending points on a hint.
    func hintConfirmAlert(isPresented: Binding<Bool>, onConfirm: @escaping () -> Void) -> some View {
        alert("Show a letter?", isPresented: isPresented) {
            Button("Show a letter", action: onConfirm)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Using a hint cuts the points you'll earn for this word in half.")
        }
    }
}
