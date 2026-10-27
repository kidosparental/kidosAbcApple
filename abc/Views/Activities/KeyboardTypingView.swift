//
//  KeyboardTypingView.swift
//  abc
//
//  Created on 12/02/25.
//

import SwiftUI
import SwiftData
import AVFoundation

// MARK: - Typing Assist (Hints + Teaching)

/// Central tuning knobs for the hint + teaching systems shared by the two
/// typing activities (`KeyboardTypingView` and `DragAndDropTypingView`).
/// All of the "magic numbers" for the reward economics live here so they can
/// be tuned in one place.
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

// MARK: - Main View
struct KeyboardTypingView: View {
    @Bindable var exercise: QuizExercise
    /// Challenge serve: the picture is hidden so the child spells from the
    /// spoken word alone. Hints and teaching stay available as a safety net.
    var isChallenge: Bool = false
    var finishCB: (ActivityOutcome) -> Void

    @Environment(\.verticalSizeClass) var verticalSizeClass

    @AppStorage("pointsPerCorrectAnswer") private var pointsPerCorrectAnswer: Int = 50
    @AppStorage("points") private var points: Int = 0

    // MARK: - State Properties
    @State private var targetWord = ""
    @State private var typedText = ""

    // Keyboard focus
    @FocusState private var isTextFieldFocused: Bool

    // Shake animation for incorrect attempts
    @State private var shakeOffset: CGFloat = 0
    @State private var wrongAttempts = 0

    // Hint + teaching state
    /// Number of letters revealed as ghosts (left-to-right, display only).
    /// Resets per word.
    @State private var revealedHints = 0
    /// Number of hint-button presses — this is what halves the points. Kept
    /// separate from `revealedHints` so skipping past letters the child
    /// already typed correctly doesn't multi-halve the reward.
    @State private var hintPresses = 0
    /// Confirmation before spending points on a hint.
    @State private var showHintConfirm = false
    /// Blocks keystrokes while a wrong answer's shake/clear is in flight, so
    /// rapid typing can't re-trigger `checkAnswer()` once per extra key.
    @State private var inputLocked = false
    /// The text to snap back to while `inputLocked` — a fixed snapshot, not
    /// the onChange `oldValue`, which would ping-pong between the two values.
    @State private var lockedText = ""
    /// Once `wrongAttempts` crosses the threshold, guided teaching takes over.
    @State private var isTeaching = false
    /// Speaks hint/teaching letters aloud.
    @State private var assistSpeech = AVSpeechSynthesizer()
    /// Auto-plays the word once when the exercise appears (like Easy mode).
    @State private var hasAutoSpoken = false
    @AppStorage("showSpeakerGlobal") private var showSpeakerGlobal: Bool = true
    
    // Adaptive sizing
    @State private var letterSize: CGFloat = 70

    // Manually-tracked keyboard height so we can shrink the layout to fit above it
    @State private var keyboardHeight: CGFloat = 0

    /// Blocks the keyboard from coming up. Set whenever this view is no
    /// longer the "active typing screen" — e.g. the success overlay is up
    /// (`activityDidSucceed`) or the parent challenge / settings flow is
    /// running (`protectedLinkOpened`). Cleared by `protectedLinkClosed`.
    /// The success case is one-shot: once set it stays set for the rest of
    /// this view's lifetime, because a fresh `KeyboardTypingView` is created
    /// for the next exercise when the user taps Next.
    @State private var keyboardPaused = false

    // MARK: - View Body
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Main content - use width/height ratio for better iPad landscape detection
                if geo.size.width > geo.size.height {
                    landscapeLayout(size: geo.size, keyboardOverlap: keyboardOverlap(for: geo))
                } else {
                    portraitLayout(size: geo.size)
                }
            }
            // Teaching banner overlaid so it never consumes layout space from
            // the image/slots. (The hint button lives in MainView's HUD so it
            // lines up with the settings gear; it reaches us via notification.)
            .overlay(alignment: .top) { teachingBanner }
            .onAppear {
                setupGame()
                calculateLetterSize(for: geo.size)
                autoSpeakWord()
            }
            .onChange(of: geo.size) { oldSize, newSize in
                calculateLetterSize(for: newSize)
            }
            .onChange(of: verticalSizeClass) { oldValue, newValue in
                calculateLetterSize(for: geo.size)
            }
            .onChange(of: keyboardHeight) { _, _ in
                calculateLetterSize(for: geo.size)
            }
            .onChange(of: typedText) { oldValue, newValue in
                handleTextChange(from: oldValue, to: newValue)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
                updateKeyboardHeight(from: note)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { note in
                let duration = note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0.25
                withAnimation(.easeOut(duration: duration)) {
                    keyboardHeight = 0
                }
                // Clear our focus state so SwiftUI doesn't immediately re-focus
                // the hidden TextField (which would re-show the keyboard, e.g.
                // when the parent settings sheet is being presented).
                isTextFieldFocused = false
            }
            .onReceive(NotificationCenter.default.publisher(for: .protectedLinkOpened)) { _ in
                // Settings was tapped. Pause keyboard so taps on the visible
                // portion of the typing screen (the verification sheet only
                // covers ~420pt) can't pop the QWERTY back up alongside the
                // number pad.
                keyboardPaused = true
                isTextFieldFocused = false
                dismissAllKeyboards()
            }
            .onReceive(NotificationCenter.default.publisher(for: .protectedLinkClosed)) { _ in
                // Sheet was cancelled or the user navigated back from
                // settings. Only un-pause if we weren't also paused by a
                // success (the view is destroyed on Next, so success
                // shouldn't have to coexist with this — but be defensive).
                keyboardPaused = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    guard !keyboardPaused else { return }
                    isTextFieldFocused = true
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .hintRequested)) { _ in
                // The HUD's lightbulb was tapped.
                guard !isTeaching, !keyboardPaused else { return }
                if revealedHints >= targetWord.count {
                    revealNextHint()
                } else {
                    showHintConfirm = true
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .activityDidSucceed)) { _ in
                // Correct answer. Pause permanently for this view's lifetime
                // so taps anywhere on the success overlay (or pass-through
                // events) can never bring the keyboard back. View is replaced
                // when the user taps Next.
                keyboardPaused = true
                isTextFieldFocused = false
                dismissAllKeyboards()
            }
        }
    }

    /// Hammer the keyboard down at the UIKit level. SwiftUI's @FocusState
    /// changes aren't always enough — the system keyboard lives in its own
    /// window above SwiftUI, so we walk every window and ask each to end
    /// editing.
    private func dismissAllKeyboards() {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .forEach { $0.endEditing(true) }
    }

    /// How far the keyboard actually intrudes into THIS view. `keyboardHeight`
    /// is measured from the bottom of the screen, but this view's bottom edge
    /// sits ~100pt above that (control bar + safe area) — reserving the full
    /// keyboard height squeezes the image/slots far more than needed.
    private func keyboardOverlap(for geo: GeometryProxy) -> CGFloat {
        let bottomGap = max(0, UIScreen.main.bounds.maxY - geo.frame(in: .global).maxY)
        return max(0, keyboardHeight - bottomGap)
    }

    private func updateKeyboardHeight(from note: Notification) {
        guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let screenMaxY = UIScreen.main.bounds.maxY
        let visible = max(0, screenMaxY - frame.minY)
        let duration = note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0.25
        withAnimation(.easeOut(duration: duration)) {
            keyboardHeight = visible
        }
    }
    
    // MARK: - Adaptive Sizing

    /// Maximum letters per row before wrapping to a second row
    private let maxLettersPerRow = 6

    /// Split the target word into rows, balancing letters per row
    private var letterRows: [Range<Int>] {
        let n = targetWord.count
        guard n > maxLettersPerRow else {
            return [0..<n]
        }
        let half = (n + 1) / 2
        return [0..<half, half..<n]
    }

    private func calculateLetterSize(for size: CGSize) {
        let letterCount = targetWord.count
        guard letterCount > 0 else {
            letterSize = 70
            return
        }

        // Determine available width based on orientation
        let availableWidth: CGFloat
        let isLandscape = size.width > size.height
        let isKeyboardUp = keyboardHeight > 0

        if isLandscape && !isKeyboardUp {
            // Landscape with no keyboard: Letters are on the right side
            let imageWidth = size.width * 0.4
            let layoutSpacing: CGFloat = 30
            let sideMargin: CGFloat = 40
            availableWidth = size.width - imageWidth - layoutSpacing - sideMargin
        } else {
            // Portrait OR landscape-with-keyboard: Letters span full width
            let horizontalPadding: CGFloat = 40
            availableWidth = size.width - (horizontalPadding * 2)
        }

        let containerPadding: CGFloat = 40
        let spacing: CGFloat = 12

        // Size based on the longest row, not the whole word
        let lettersPerRow = letterRows.map { $0.count }.max() ?? letterCount
        let totalSpacing = spacing * CGFloat(max(lettersPerRow - 1, 0))
        let effectiveWidth = availableWidth - containerPadding - totalSpacing

        let idealSize = effectiveWidth / CGFloat(lettersPerRow)

        let minSize: CGFloat = 36
        // Landscape with the keyboard up is the only layout that still fits
        // everything above the keyboard, so cap slot size there; portrait
        // scrolls instead and keeps full-size slots.
        let maxSize: CGFloat = (isLandscape && isKeyboardUp) ? 64 : 80
        letterSize = min(max(idealSize, minSize), maxSize)
    }

    // MARK: - Layouts
    
    // 📱 Portrait: fixed-size image + slots stacked top-down inside a
    // ScrollView. The keyboard overlays the bottom instead of resizing
    // anything — the image is always 200pt, and on small screens / long words
    // the content can be scrolled up manually to uncover the slots.
    func portraitLayout(size: CGSize) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                // Image with speaker button
                VStack(spacing: 8) {
                    KidosImage(exercise: exercise, questionFormat: exercise.questionFormat, hidePicture: isChallenge)
                        .frame(maxHeight: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
                }
                .padding(.horizontal)
                .padding(.top, 20)

                typingArea
                    .padding(.bottom, 20)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
    
    // 📺 Landscape: Image Left, Interactive Elements Right.
    // When the keyboard is up we stack vertically (image on top, text boxes
    // below) so the keyboard rests directly beneath the text boxes instead of
    // making them appear shoved to one side.
    @ViewBuilder
    func landscapeLayout(size: CGSize, keyboardOverlap: CGFloat) -> some View {
        if keyboardHeight > 0 {
            landscapeKeyboardUpLayout(size: size, keyboardOverlap: keyboardOverlap)
        } else {
            HStack(spacing: 20) {
                // Left: Image with speaker button
                VStack(spacing: 12) {
                    Spacer()

                    KidosImage(exercise: exercise, questionFormat: exercise.questionFormat, hidePicture: isChallenge)
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: size.width * 0.5, maxHeight: size.height * 0.85)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .shadow(color: .black.opacity(0.5), radius: 15, x: 0, y: 8)

                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
                .frame(width: size.width * 0.5)

                // Right: Typing area
                VStack(spacing: 30) {
                    Spacer()

                    typingArea

                    Spacer()
                }
                .frame(maxWidth: .infinity)
                .padding(.trailing, 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // Landscape, keyboard-up: vertical stack so image + text boxes shift up
    // and the keyboard ends up directly beneath the slots. The image expands
    // to fill all the space between the top HUD and the typing slots, and the
    // speaker button scales with it so it doesn't dominate small images.
    private func landscapeKeyboardUpLayout(size: CGSize, keyboardOverlap: CGFloat) -> some View {
        // Reference height we consider "normal" for the image — used to derive
        // a scale factor for the speaker button so it shrinks with the image.
        let referenceImageHeight: CGFloat = 240

        return VStack(spacing: 12) {
            GeometryReader { imgGeo in
                let speakerScale = max(0.45, min(1.0, imgGeo.size.height / referenceImageHeight))

                KidosImage(
                    exercise: exercise,
                    questionFormat: exercise.questionFormat,
                    speakerScale: speakerScale,
                    hidePicture: isChallenge
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            typingArea
        }
        .padding(.horizontal)
        .padding(.top, 16)
        .padding(.bottom, 12 + keyboardOverlap)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeOut(duration: 0.25), value: keyboardHeight)
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    // MARK: - Child Views
    
    private var typingArea: some View {
        VStack(spacing: keyboardHeight > 0 ? 12 : 20) {
            // Letter slots showing typed letters (wraps for long words)
            VStack(spacing: 10) {
                ForEach(Array(letterRows.enumerated()), id: \.offset) { _, range in
                    HStack(spacing: 12) {
                        ForEach(range, id: \.self) { index in
                            LetterSlotView(
                                letter: index < typedText.count ? String(typedText[typedText.index(typedText.startIndex, offsetBy: index)]) : nil,
                                ghostLetter: ghostLetter(at: index),
                                letterSize: letterSize,
                                isActive: index == typedText.count,
                                isTeachingTarget: isTeaching && index == typedText.count
                            )
                        }
                    }
                }
            }
            .offset(x: shakeOffset)
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(hex: "4E342E").opacity(0.6))
                    .shadow(color: .black.opacity(0.3), radius: 15, x: 0, y: 8)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                // Don't refocus when keyboard is paused (success overlay up,
                // or settings flow active).
                guard !keyboardPaused else { return }
                isTextFieldFocused = true
            }


            // Hidden text field for keyboard input
            // Keep small size (not 0x0) so it can properly receive focus.
            // axis: .vertical makes the return key insert a newline instead of
            // submitting — a submit resigns the keyboard, which then fights the
            // auto-refocus logic and bounces up and down. The newline itself is
            // immediately stripped by the letters-only filter in
            // handleTextChange, so return is a true no-op.
            TextField("", text: $typedText, axis: .vertical)
                .textInputAutocapitalization(.characters)
                .disableAutocorrection(true)
                .autocorrectionDisabled(true)
                .keyboardType(.asciiCapable)
                .focused($isTextFieldFocused)
                .frame(width: 1, height: 1)
                .opacity(0.001)
                .accessibilityHidden(true)
                // Hard-disable while paused so even programmatic focus
                // attempts (from a stray render) can't open the keyboard.
                .disabled(keyboardPaused)
        }
        .onAppear {
            // Auto-focus when view appears for better UX
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                guard !keyboardPaused else { return }
                isTextFieldFocused = true
            }
        }
        .alert("Show a letter?", isPresented: $showHintConfirm) {
            Button("Show a letter") { revealNextHint() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Using a hint cuts the points you'll earn for this word in half.")
        }
    }

    // MARK: - Floating Assist Controls (Teaching banner)

    @ViewBuilder
    private var teachingBanner: some View {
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

    /// The dimmed "ghost" letter to show in an as-yet-unfilled slot: revealed
    /// hint letters (left-to-right), plus every letter while teaching.
    private func ghostLetter(at index: Int) -> String? {
        guard index >= typedText.count, index < targetWord.count else { return nil }
        guard isTeaching || index < revealedHints else { return nil }
        let char = targetWord[targetWord.index(targetWord.startIndex, offsetBy: index)]
        return String(char)
    }

    /// Longest prefix of `typedText` that matches the target word.
    private var correctPrefix: String {
        var length = 0
        for (typed, expected) in zip(typedText, targetWord) {
            guard typed == expected else { break }
            length += 1
        }
        return String(targetWord.prefix(length))
    }

    private func revealNextHint() {
        guard revealedHints < targetWord.count else { return }

        // Keep the letters the child already got right; drop the wrong ones.
        let keep = correctPrefix
        if typedText != keep {
            withAnimation(.easeOut(duration: 0.2)) {
                typedText = keep
            }
        }

        // Reveal the next letter the child doesn't have yet — never re-reveal
        // something they already typed correctly.
        revealedHints = min(targetWord.count, max(revealedHints, keep.count) + 1)
        hintPresses += 1

        // Optional "constant punishment" dial: drain banked points per press.
        if TypingAssistConfig.bankPenaltyPerHint > 0 {
            points = max(0, points - TypingAssistConfig.bankPenaltyPerHint)
        }

        // Speak the newly revealed letter.
        speakLetter(targetWord[targetWord.index(targetWord.startIndex, offsetBy: revealedHints - 1)])

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        isTextFieldFocused = true
    }

    private func speakLetter(_ char: Character) {
        if assistSpeech.isSpeaking { assistSpeech.stopSpeaking(at: .immediate) }
        let utterance = AVSpeechUtterance(string: String(char).lowercased())
        utterance.voice = AVSpeechSynthesisVoice(language: exercise.languageCode ?? "en-US")
        utterance.rate = 0.4
        utterance.pitchMultiplier = 1.1
        utterance.volume = 1.0
        assistSpeech.speak(utterance)
    }

    /// Speak the whole word once when a new exercise appears, like Easy mode's
    /// auto-play. Gated by the Show Speaker Button setting so parents who hide
    /// the speaker (to make spelling harder) don't get the word read aloud.
    private func autoSpeakWord() {
        guard showSpeakerGlobal, !hasAutoSpoken,
              let answer = exercise.answer, !answer.isEmpty else { return }
        hasAutoSpoken = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if assistSpeech.isSpeaking { assistSpeech.stopSpeaking(at: .immediate) }
            let utterance = AVSpeechUtterance(string: answer.lowercased())
            utterance.voice = AVSpeechSynthesisVoice(language: exercise.languageCode ?? "en-US")
            utterance.rate = 0.4
            utterance.pitchMultiplier = 1.1
            utterance.volume = 1.0
            assistSpeech.speak(utterance)
        }
    }

    private func enterTeachingMode() {
        guard !isTeaching else { return }
        exercise.teachingCount += 1
        // Second escalation on this word: inline teaching didn't stick last
        // time, so hand off to the mini-lesson instead of ghosting the word
        // again. Stop cleanly — no teaching state, no finishCB.
        if exercise.teachingCount >= 2 {
            if assistSpeech.isSpeaking { assistSpeech.stopSpeaking(at: .immediate) }
            keyboardPaused = true
            isTextFieldFocused = false
            dismissAllKeyboards()
            NotificationCenter.default.post(name: .lessonSuggested, object: exercise)
            return
        }
        isTeaching = true
        // Let the HUD hide its hint button for the rest of this word.
        NotificationCenter.default.post(name: .teachingDidStart, object: nil)
        inputLocked = false
        typedText = ""
        // Teaching reveals the whole word, so this word earns the floor amount.
        revealedHints = targetWord.count
        hintPresses = max(hintPresses, Int.bitWidth)
        // Nudge the first letter.
        if let first = targetWord.first { speakLetter(first) }
        isTextFieldFocused = true
    }

    // MARK: - Game Logic

    private func setupGame() {
        targetWord = (exercise.answer ?? "").uppercased()
        typedText = ""
        wrongAttempts = 0
        shakeOffset = 0
        revealedHints = 0
        hintPresses = 0
        inputLocked = false
        isTeaching = false
    }

    private func handleTextChange(from oldValue: String, to newValue: String) {
        // While a wrong answer's shake/clear is playing, swallow every
        // keystroke — otherwise each extra key re-fills the word and
        // re-triggers checkAnswer(), racking up wrong attempts in one burst.
        if inputLocked {
            if newValue != lockedText { typedText = lockedText }
            return
        }

        // Convert to uppercase and limit to target word length
        let uppercased = newValue.uppercased()

        // Only allow letters
        let filtered = String(uppercased.filter { $0.isLetter })

        // In teaching mode, only accept the correct next letter so the child
        // builds the word one right letter at a time. Wrong keys are ignored.
        if isTeaching {
            handleTeachingInput(filtered)
            return
        }

        // Limit to target word length
        if filtered.count > targetWord.count {
            typedText = String(filtered.prefix(targetWord.count))
        } else if filtered != typedText {
            typedText = filtered
        }

        // Check answer only on the transition to a full word, so re-renders
        // or clamped extra keys can't evaluate the same attempt twice.
        if typedText.count == targetWord.count && oldValue.count < targetWord.count {
            checkAnswer()
        }
    }

    /// Teaching mode input: keep only the correct prefix. If the child typed
    /// the right next letter, advance and speak the following one; otherwise
    /// snap back to the current correct prefix (ignore the wrong key).
    private func handleTeachingInput(_ filtered: String) {
        let correctPrefix = String(targetWord.prefix(filtered.count))
        if filtered == correctPrefix {
            typedText = filtered
            if typedText.count == targetWord.count {
                checkAnswer()
            } else {
                // Speak the next letter to prompt them.
                let nextIndex = targetWord.index(targetWord.startIndex, offsetBy: typedText.count)
                speakLetter(targetWord[nextIndex])
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        } else {
            // Wrong key — gentle nudge, revert to the good prefix.
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            typedText = String(targetWord.prefix(max(0, filtered.count - 1)))
        }
    }

    private func checkAnswer() {
        if typedText == targetWord {
            keyboardPaused = true
            isTextFieldFocused = false
            dismissAllKeyboards()
            // Tell any other view in the hierarchy that an activity just
            // succeeded so they can drop their own keyboards.
            NotificationCenter.default.post(name: .activityDidSucceed, object: nil)
            finishCB(ActivityOutcome(
                score: TypingAssistConfig.earnedPoints(base: pointsPerCorrectAnswer, hints: hintPresses),
                hintPresses: hintPresses,
                wrongAttempts: wrongAttempts,
                usedTeaching: isTeaching
            ))
        } else {
            // Wrong answer - shake animation
            wrongAttempts += 1
            exercise.recordIncorrectAttempt()

            // Escalate to guided teaching once they've struggled enough.
            if wrongAttempts >= TypingAssistConfig.teachAfterWrongAttempts {
                enterTeachingMode()
                return
            }

            // Freeze input until the slots are cleared below, so one burst of
            // fast typing can only ever count as a single wrong attempt.
            lockedText = typedText
            inputLocked = true

            // Error haptic
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.error)
            
            withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                shakeOffset = 10
            }
            
            // Shake back and forth
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                    shakeOffset = -10
                }
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                    shakeOffset = 0
                }
            }
            
            // Clear typed text once the shake is done so the user immediately
            // sees the slots empty and ready for another attempt. Unlock
            // first — the locked guard would otherwise swallow this clear too.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                inputLocked = false
                withAnimation(.easeOut(duration: 0.2)) {
                    typedText = ""
                }
                // Keep keyboard focused so user can try again
                isTextFieldFocused = true
            }
        }
    }
}

// MARK: - Component Views

struct LetterSlotView: View {
    let letter: String?
    /// Dimmed hint letter shown when the slot has no typed letter yet.
    var ghostLetter: String? = nil
    var letterSize: CGFloat = 70
    var isActive: Bool = false
    /// Highlights this slot as the letter the child should enter next during
    /// guided teaching.
    var isTeachingTarget: Bool = false

    @State private var pulseAnimation = false
    @State private var teachGlow = false

    var body: some View {
        ZStack {
            // Background
            RoundedRectangle(cornerRadius: letterSize * 0.21)
                .fill(
                    isActive
                    ? Color(hex: "81C784").opacity(0.3)
                    : Color(hex: "5D4037").opacity(letter != nil ? 0.3 : 0.6)
                )

            // Border
            RoundedRectangle(cornerRadius: letterSize * 0.21)
                .strokeBorder(
                    isActive
                    ? Color(hex: "66BB6A").opacity(0.9)
                    : Color(hex: "A1887F").opacity(0.6),
                    lineWidth: isActive ? 3 : 2
                )

            // Teaching target glow
            if isTeachingTarget {
                RoundedRectangle(cornerRadius: letterSize * 0.21)
                    .stroke(Color(hex: "FFD54F"), lineWidth: 4)
                    .shadow(color: Color(hex: "FFD54F").opacity(0.9), radius: teachGlow ? 12 : 4)
                    .opacity(teachGlow ? 1.0 : 0.5)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                            teachGlow = true
                        }
                    }
            }

            // Pulsing cursor for active slot
            if isActive && letter == nil && ghostLetter == nil {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(hex: "66BB6A"))
                    .frame(width: 3, height: letterSize * 0.5)
                    .opacity(pulseAnimation ? 0.2 : 1.0)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                            pulseAnimation = true
                        }
                    }
            }

            // Typed letter, or a dimmed ghost hint if the slot is still empty.
            if let letter = letter {
                Text(letter)
                    .font(.system(size: letterSize * 0.51, weight: .bold, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(hex: "FFCC80"), Color(hex: "FFB74D")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .transition(.scale.combined(with: .opacity))
            } else if let ghostLetter = ghostLetter {
                Text(ghostLetter)
                    .font(.system(size: letterSize * 0.51, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "FFCC80").opacity(0.35))
            }
        }
        .frame(width: letterSize, height: letterSize * 1.14)
        .scaleEffect(isActive ? 1.05 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isActive)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: letter)
    }
}
