//
//  KeyboardTypingView.swift
//  abc
//
//  Created on 12/02/25.
//

import SwiftUI
import SwiftData
import AVFoundation

// MARK: - Main View
struct KeyboardTypingView: View {
    @Bindable var exercise: QuizExercise
    var finishCB: (Int) -> Void

    @Environment(\.verticalSizeClass) var verticalSizeClass

    // MARK: - State Properties
    @State private var targetWord = ""
    @State private var typedText = ""

    // Keyboard focus
    @FocusState private var isTextFieldFocused: Bool
    
    // Shake animation for incorrect attempts
    @State private var shakeOffset: CGFloat = 0
    @State private var wrongAttempts = 0
    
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
                    landscapeLayout(size: geo.size)
                } else {
                    portraitLayout(size: geo.size)
                }
            }
            .onAppear {
                setupGame()
                calculateLetterSize(for: geo.size)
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
                handleTextChange(newValue)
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
        // Cap slot size more aggressively when the keyboard is up so 2-row
        // words don't dominate the remaining vertical space.
        let maxSize: CGFloat = keyboardHeight > 0 ? 56 : 80
        letterSize = min(max(idealSize, minSize), maxSize)
    }

    // MARK: - Layouts
    
    // 📱 Portrait: When the keyboard appears, reserve space for it with bottom
    // padding (and disable SwiftUI's automatic offset) so the entire content
    // shrinks to fit above the keyboard instead of being pushed off-screen.
    func portraitLayout(size: CGSize) -> some View {
        let isKeyboardUp = keyboardHeight > 0
        let availableHeight = size.height - keyboardHeight - 32 // padding budget

        return VStack(spacing: 12) {
            KidosImage(exercise: exercise, questionFormat: exercise.questionFormat)
                .frame(maxHeight: imageHeight(for: availableHeight, keyboardUp: isKeyboardUp))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)

            Spacer(minLength: 0)

            typingArea
        }
        .padding(.horizontal)
        .padding(.top, 16)
        .padding(.bottom, 12 + keyboardHeight)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeOut(duration: 0.25), value: keyboardHeight)
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    private func imageHeight(for availableHeight: CGFloat, keyboardUp: Bool) -> CGFloat {
        let typingAreaEstimate: CGFloat = 220 // approx height of slots + padding
        let remaining = max(0, availableHeight - typingAreaEstimate)
        if keyboardUp {
            // Cap aggressively so the slots are always visible on small phones,
            // but enforce a minimum so the image doesn't vanish when vertical
            // space is very tight (e.g. iPhone landscape with the keyboard up).
            return max(80, min(remaining, 130))
        } else {
            return min(remaining, 200)
        }
    }
    
    // 📺 Landscape: Image Left, Interactive Elements Right.
    // When the keyboard is up we stack vertically (image on top, text boxes
    // below) so the keyboard rests directly beneath the text boxes instead of
    // making them appear shoved to one side.
    @ViewBuilder
    func landscapeLayout(size: CGSize) -> some View {
        if keyboardHeight > 0 {
            landscapeKeyboardUpLayout(size: size)
        } else {
            HStack(spacing: 20) {
                // Left: Image with speaker button
                VStack(spacing: 12) {
                    Spacer()

                    KidosImage(exercise: exercise, questionFormat: exercise.questionFormat)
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
    private func landscapeKeyboardUpLayout(size: CGSize) -> some View {
        // Reference height we consider "normal" for the image — used to derive
        // a scale factor for the speaker button so it shrinks with the image.
        let referenceImageHeight: CGFloat = 240

        return VStack(spacing: 12) {
            GeometryReader { imgGeo in
                let speakerScale = max(0.45, min(1.0, imgGeo.size.height / referenceImageHeight))

                KidosImage(
                    exercise: exercise,
                    questionFormat: exercise.questionFormat,
                    speakerScale: speakerScale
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
        .padding(.bottom, 12 + keyboardHeight)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeOut(duration: 0.25), value: keyboardHeight)
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    // MARK: - Child Views
    
    private var typingArea: some View {
        VStack(spacing: 20) {
            // Letter slots showing typed letters (wraps for long words)
            VStack(spacing: 10) {
                ForEach(Array(letterRows.enumerated()), id: \.offset) { _, range in
                    HStack(spacing: 12) {
                        ForEach(range, id: \.self) { index in
                            LetterSlotView(
                                letter: index < typedText.count ? String(typedText[typedText.index(typedText.startIndex, offsetBy: index)]) : nil,
                                letterSize: letterSize,
                                isActive: index == typedText.count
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
            // Keep small size (not 0x0) so it can properly receive focus
            TextField("", text: $typedText)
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
    }
    
    // MARK: - Game Logic
    
    private func setupGame() {
        targetWord = (exercise.answer ?? "").uppercased()
        typedText = ""
        wrongAttempts = 0
        shakeOffset = 0
    }
    
    private func handleTextChange(_ newValue: String) {
        // Convert to uppercase and limit to target word length
        let uppercased = newValue.uppercased()
        
        // Only allow letters
        let filtered = String(uppercased.filter { $0.isLetter })
        
        // Limit to target word length
        if filtered.count > targetWord.count {
            typedText = String(filtered.prefix(targetWord.count))
        } else if filtered != typedText {
            typedText = filtered
        }
        
        // Check answer when complete
        if typedText.count == targetWord.count {
            checkAnswer()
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
            finishCB(100)
        } else {
            // Wrong answer - shake animation
            wrongAttempts += 1
            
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
            // sees the slots empty and ready for another attempt.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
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
    var letterSize: CGFloat = 70
    var isActive: Bool = false
    
    @State private var pulseAnimation = false
    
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
            
            // Pulsing cursor for active slot
            if isActive && letter == nil {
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
            
            // Letter text if present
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
            }
        }
        .frame(width: letterSize, height: letterSize * 1.14)
        .scaleEffect(isActive ? 1.05 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isActive)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: letter)
    }
}
