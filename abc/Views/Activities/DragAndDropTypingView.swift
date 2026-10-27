//
//  ChildTypingActivityView.swift
//  abc
//
//  Created by Ansis Atteka on 10/12/25.
//  Refactored by Gemini on 10/16/25.
//
import SwiftUI
import SwiftData
import AVFoundation

// MARK: - Model
struct DraggableLetter: Identifiable, Equatable {
    let id = UUID()
    let text: String
    var isPlaced: Bool = false
}

// MARK: - Preferences
struct DropZonePreferenceKey: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

// MARK: - Main View
struct DragAndDropTypingView: View {
    @Bindable var exercise: QuizExercise
    /// Challenge serve: the picture is hidden so the child spells from the
    /// spoken word alone. Hints and teaching stay available as a safety net.
    var isChallenge: Bool = false
    var finishCB: (ActivityOutcome) -> Void

    @Environment(\.verticalSizeClass) var verticalSizeClass

    @AppStorage("pointsPerCorrectAnswer") private var pointsPerCorrectAnswer: Int = 50
    @AppStorage("points") private var points: Int = 0

    // MARK: - State Properties
    @State private var allLetters: [DraggableLetter] = []
    @State private var slots: [DraggableLetter?] = []
    @State private var targetWord = ""

    // Hint + teaching state
    /// Letters revealed as ghosts in the drop slots (left-to-right, display
    /// only). Resets per word.
    @State private var revealedHints = 0
    /// Number of hint-button presses — this is what halves the points. Kept
    /// separate from `revealedHints` so skipping past letters the child
    /// already placed correctly doesn't multi-halve the reward.
    @State private var hintPresses = 0
    @State private var showHintConfirm = false
    @State private var isTeaching = false
    @State private var wrongAttempts = 0
    @State private var assistSpeech = AVSpeechSynthesizer()
    /// Auto-plays the word once when the exercise appears (like Easy mode).
    @State private var hasAutoSpoken = false
    @AppStorage("showSpeakerGlobal") private var showSpeakerGlobal: Bool = true
    
    // Stores the screen location (frame) of every slot
    @State private var dropZones: [Int: CGRect] = [:]
    
    // Track which slot is being hovered over
    @State private var hoveredSlotIndex: Int?
    
    // Track current drag location
    @State private var currentDragLocation: CGPoint?

    // Adaptive letter sizing
    @State private var letterSize: CGFloat = 70

    // Shake animation for wrong-order attempts on the drop area
    @State private var dropAreaShake: CGFloat = 0

    // Text-to-speech
    private let speechSynthesizer = AVSpeechSynthesizer()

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
            // Teaching banner overlaid so it never consumes layout space from
            // the image/slots. (The hint button lives in MainView's HUD so it
            // lines up with the settings gear; it reaches us via notification.)
            .overlay(alignment: .top) { teachingBanner }
            .coordinateSpace(name: "GameArea")
            .onPreferenceChange(DropZonePreferenceKey.self) { preferences in
                self.dropZones = preferences
            }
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
            .onReceive(NotificationCenter.default.publisher(for: .hintRequested)) { _ in
                // The HUD's lightbulb was tapped.
                guard !isTeaching else { return }
                if revealedHints >= targetWord.count {
                    revealNextHint()
                } else {
                    showHintConfirm = true
                }
            }
        }
    }
    
    // MARK: - Adaptive Sizing
    private func calculateLetterSize(for size: CGSize) {
        let letterCount = targetWord.count
        guard letterCount > 0 else {
            letterSize = 70
            return
        }
        
        // Determine available width based on orientation
        let availableWidth: CGFloat
        let isLandscape = size.width > size.height
        
        if isLandscape {
            // Landscape: Letters are on the right side, image takes ~50% + spacing
            let imageWidth = size.width * 0.5
            let layoutSpacing: CGFloat = 20 // HStack spacing between image and letter area
            let sideMargin: CGFloat = 40 // Trailing padding
            availableWidth = size.width - imageWidth - layoutSpacing - sideMargin
        } else {
            // Portrait: Letters span full width
            let horizontalPadding: CGFloat = 40
            availableWidth = size.width - (horizontalPadding * 2)
        }
        
        // Calculate available width (accounting for spacing between letters and container padding)
        let containerPadding: CGFloat = 40 // Padding inside the letter container
        let spacing: CGFloat = 12
        let totalSpacing = spacing * CGFloat(letterCount - 1)
        let effectiveWidth = availableWidth - containerPadding - totalSpacing
        
        // Calculate ideal letter size
        let idealSize = effectiveWidth / CGFloat(letterCount)
        
        // Clamp between min and max sizes
        let minSize: CGFloat = 45
        let maxSize: CGFloat = 80
        letterSize = min(max(idealSize, minSize), maxSize)
    }

    // MARK: - Layouts

    // 📱 Portrait: Everything stacked vertically
    func portraitLayout(size: CGSize) -> some View {
        VStack(spacing: 12) {
            // Image with speaker button
            HStack {
                Spacer()
                
                KidosImage(exercise: exercise, questionFormat: exercise.questionFormat, hidePicture: isChallenge)
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: size.width * 0.85, maxHeight: size.height * 0.35)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
                
                Spacer()
                
            }
            .padding(.horizontal)
            .padding(.top, 20)

            Spacer()
            
            dropArea
            
            Spacer()
            
            dragArea
                .padding(.bottom, 30)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // 📺 Landscape: Image Left, Interactive Elements Right
    func landscapeLayout(size: CGSize) -> some View {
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
            
            // Right: Letters & Drop Zones
            VStack(spacing: 30) {
                Spacer()
                
                dropArea
                
                Spacer()
                
                dragArea
                
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .padding(.trailing, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Child Views
    
    private var dropArea: some View {
      VStack(spacing: 16) {
        HStack(spacing: 12) {
            ForEach(0..<slots.count, id: \.self) { index in
                ZStack {
                    // The Visual Slot Background
                    SlotBackgroundView(
                        isHighlighted: hoveredSlotIndex == index,
                        hasLetter: slots[index] != nil,
                        isTeachingTarget: isTeaching && index == nextEmptySlotIndex
                    )
                    .background(GeometryReader { geo in
                        Color.clear.preference(
                            key: DropZonePreferenceKey.self,
                            value: [index: geo.frame(in: .named("GameArea"))]
                        )
                    })

                    // Dimmed ghost hint for empty slots the child has unlocked.
                    if slots[index] == nil, let ghost = ghostLetter(at: index) {
                        Text(ghost)
                            .font(.system(size: letterSize * 0.51, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "FFCC80").opacity(0.35))
                    }

                    // If there is a letter here, show it and make it draggable
                    if let letter = slots[index] {
                        DraggableLetterItem(
                            letter: letter,
                            letterSize: letterSize,
                            onDragChanged: { location in
                                handleDragChanged(location: location)
                            },
                            onDragEnd: { dragLocation, droppedLetter in
                                handleDragEnd(letter: droppedLetter, location: dragLocation, originalSlotIndex: index)
                            },
                            onTap: { tappedLetter in
                                // Tap on a placed letter returns it to the pool
                                returnLetterToPool(letter: tappedLetter, fromSlotIndex: index)
                            }
                        )
                    }
                }
                .frame(width: letterSize, height: letterSize * 1.14)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: hoveredSlotIndex)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(hex: "4E342E").opacity(0.6))
                .shadow(color: .black.opacity(0.3), radius: 15, x: 0, y: 8)
        )
        .offset(x: dropAreaShake)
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

    /// Index of the first empty slot (the one teaching points at), or nil.
    private var nextEmptySlotIndex: Int? {
        slots.firstIndex(where: { $0 == nil })
    }

    private func ghostLetter(at index: Int) -> String? {
        guard index < targetWord.count else { return nil }
        guard isTeaching || index < revealedHints else { return nil }
        let char = targetWord[targetWord.index(targetWord.startIndex, offsetBy: index)]
        return String(char)
    }

    /// Length of the leading run of slots whose placed letter matches the
    /// target word.
    private var correctPrefixLength: Int {
        var length = 0
        for (index, slot) in slots.enumerated() {
            guard let slot,
                  slot.text == String(targetWord[targetWord.index(targetWord.startIndex, offsetBy: index)])
            else { break }
            length += 1
        }
        return length
    }

    private func revealNextHint() {
        guard revealedHints < targetWord.count else { return }

        // Keep the letters the child already placed right; return everything
        // after the correct prefix to the pool.
        let keep = correctPrefixLength
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            for index in keep..<slots.count {
                if let letter = slots[index],
                   let mainIndex = allLetters.firstIndex(where: { $0.id == letter.id }) {
                    allLetters[mainIndex].isPlaced = false
                }
                slots[index] = nil
            }
        }

        // Reveal the next letter the child doesn't have yet — never re-reveal
        // something they already placed correctly.
        revealedHints = min(targetWord.count, max(revealedHints, keep) + 1)
        hintPresses += 1

        if TypingAssistConfig.bankPenaltyPerHint > 0 {
            points = max(0, points - TypingAssistConfig.bankPenaltyPerHint)
        }

        speakLetter(targetWord[targetWord.index(targetWord.startIndex, offsetBy: revealedHints - 1)])
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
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
            NotificationCenter.default.post(name: .lessonSuggested, object: exercise)
            return
        }
        isTeaching = true
        // Let the HUD hide its hint button for the rest of this word.
        NotificationCenter.default.post(name: .teachingDidStart, object: nil)
        revealedHints = targetWord.count
        // Teaching reveals the whole word, so this word earns the floor amount.
        hintPresses = max(hintPresses, Int.bitWidth)
        // Clear the board so the child rebuilds it one correct letter at a time.
        slots = Array(repeating: nil, count: targetWord.count)
        for i in allLetters.indices { allLetters[i].isPlaced = false }
        if let first = targetWord.first { speakLetter(first) }
    }

    /// In teaching mode, only the correct next letter may be placed, and it
    /// always drops into the next empty slot. Returns true if it handled the
    /// placement (so callers can skip the normal free-placement logic).
    private func teachingPlace(_ letter: DraggableLetter) -> Bool {
        guard isTeaching else { return false }
        guard let slotIndex = nextEmptySlotIndex else { return true }
        let expected = targetWord[targetWord.index(targetWord.startIndex, offsetBy: slotIndex)]

        if letter.text == String(expected) {
            guard let mainIndex = allLetters.firstIndex(where: { $0.id == letter.id }),
                  !allLetters[mainIndex].isPlaced else { return true }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                slots[slotIndex] = allLetters[mainIndex]
                allLetters[mainIndex].isPlaced = true
            }
            // Prompt the next letter, or finish.
            if let next = nextEmptySlotIndex {
                speakLetter(targetWord[targetWord.index(targetWord.startIndex, offsetBy: next)])
            }
            checkAnswer()
        } else {
            // Wrong letter — gentle nudge, leave the board as-is.
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
        return true
    }

    private var dragArea: some View {
        HStack(spacing: 12) {
            ForEach(allLetters) { letter in
                if !letter.isPlaced {
                    DraggableLetterItem(
                        letter: letter,
                        letterSize: letterSize,
                        onDragChanged: { location in
                            handleDragChanged(location: location)
                        },
                        onDragEnd: { dragLocation, droppedLetter in
                            handleDragEnd(letter: droppedLetter, location: dragLocation, originalSlotIndex: nil)
                        },
                        onTap: { tappedLetter in
                            // Tap on a pool letter sends it to the leftmost
                            // empty slot — same as a quick drag.
                            placeInLeftmostEmptySlot(letter: tappedLetter)
                        }
                    )
                    .transition(.scale.combined(with: .opacity))
                } else {
                    // Invisible placeholder to keep layout stable
                    Color.clear
                        .frame(width: letterSize, height: letterSize * 1.14)
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(hex: "6D4C41").opacity(0.4))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
                        .foregroundColor(Color(hex: "D7CCC8").opacity(0.5))
                )
                .shadow(color: .black.opacity(0.2), radius: 10, x: 0, y: 5)
        )
    }
    
    // MARK: - Game Logic
    
    private func setupGame() {
        targetWord = (exercise.answer ?? "").uppercased()
        allLetters = targetWord.map { DraggableLetter(text: String($0)) }.shuffled()
        slots = Array(repeating: nil, count: targetWord.count)
        revealedHints = 0
        hintPresses = 0
        isTeaching = false
        wrongAttempts = 0
    }
    
    /// Track drag location to highlight slots
    private func handleDragChanged(location: CGPoint) {
        currentDragLocation = location
        
        // Find which slot is being hovered
        if let targetIndex = dropZones.first(where: { $0.value.contains(location) })?.key {
            if hoveredSlotIndex != targetIndex {
                hoveredSlotIndex = targetIndex
                // Light haptic feedback when hovering over a new slot
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.impactOccurred()
            }
        } else {
            hoveredSlotIndex = nil
        }
    }
    
    /// Core logic detecting where the finger was released
    private func handleDragEnd(letter: DraggableLetter, location: CGPoint, originalSlotIndex: Int?) {
        // Clear hover state
        hoveredSlotIndex = nil
        currentDragLocation = nil

        // In teaching mode, enforce the one-correct-letter-at-a-time flow.
        if teachingPlace(letter) { return }

        // Check if drop location is inside any slot rect
        if let targetIndex = dropZones.first(where: { $0.value.contains(location) })?.key {
            
            // Medium haptic feedback for successful drop
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred()
            
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                // 1. If moving from one slot to another, clear old slot
                if let oldIndex = originalSlotIndex {
                    slots[oldIndex] = nil
                }
                
                // 2. Find the master letter record
                if let mainIndex = allLetters.firstIndex(where: { $0.id == letter.id }) {
                    
                    // 3. If target slot is occupied, bump existing letter back to pool
                    if let existingLetter = slots[targetIndex] {
                        if let existingIndex = allLetters.firstIndex(where: { $0.id == existingLetter.id }) {
                            allLetters[existingIndex].isPlaced = false
                        }
                    }
                    
                    // 4. Place new letter
                    slots[targetIndex] = allLetters[mainIndex]
                    allLetters[mainIndex].isPlaced = true
                }
            }
        } else {
            // Dropped in empty space
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                if let oldIndex = originalSlotIndex {
                    slots[oldIndex] = nil
                    if let mainIndex = allLetters.firstIndex(where: { $0.id == letter.id }) {
                        allLetters[mainIndex].isPlaced = false
                    }
                }
            }
        }
        
        checkAnswer()
    }

    /// Tap-to-place: drop the letter into the first empty slot from the left.
    private func placeInLeftmostEmptySlot(letter: DraggableLetter) {
        if teachingPlace(letter) { return }
        guard let mainIndex = allLetters.firstIndex(where: { $0.id == letter.id }) else { return }
        // Guard against rapid double-taps placing the same letter into multiple slots
        // before SwiftUI re-renders to hide it from the pool.
        guard !allLetters[mainIndex].isPlaced else { return }
        guard let emptyIndex = slots.firstIndex(where: { $0 == nil }) else { return }

        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            slots[emptyIndex] = allLetters[mainIndex]
            allLetters[mainIndex].isPlaced = true
        }

        checkAnswer()
    }

    /// Tap-to-remove: pop a placed letter back into the pool.
    private func returnLetterToPool(letter: DraggableLetter, fromSlotIndex slotIndex: Int) {
        // During teaching the placed letters are locked in to keep the guided
        // flow moving forward.
        guard !isTeaching else { return }
        guard let mainIndex = allLetters.firstIndex(where: { $0.id == letter.id }) else { return }

        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            slots[slotIndex] = nil
            allLetters[mainIndex].isPlaced = false
        }
    }

    private func checkAnswer() {
        let currentWord = slots.compactMap { $0?.text }.joined()

        guard currentWord.count == targetWord.count else {
            return
        }

        if currentWord == targetWord {
            finishCB(ActivityOutcome(
                score: TypingAssistConfig.earnedPoints(base: pointsPerCorrectAnswer, hints: hintPresses),
                hintPresses: hintPresses,
                wrongAttempts: wrongAttempts,
                usedTeaching: isTeaching
            ))
        } else {
            handleWrongOrder()
        }
    }

    /// All slots filled but the word is wrong — shake the drop area, then
    /// clear the slots and reshuffle the pool so the child can try again.
    private func handleWrongOrder() {
        wrongAttempts += 1
        exercise.recordIncorrectAttempt()

        // Escalate to guided teaching once they've struggled enough.
        if wrongAttempts >= TypingAssistConfig.teachAfterWrongAttempts {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                enterTeachingMode()
            }
            return
        }

        UINotificationFeedbackGenerator().notificationOccurred(.error)

        // Shake the drop area back and forth
        withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
            dropAreaShake = 10
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                dropAreaShake = -10
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                dropAreaShake = 0
            }
        }

        // After the shake, clear the slots and randomize the pool again.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            withAnimation(.easeOut(duration: 0.3)) {
                slots = Array(repeating: nil, count: targetWord.count)
                for i in allLetters.indices {
                    allLetters[i].isPlaced = false
                }
                allLetters.shuffle()
            }
        }
    }


}

// MARK: - Component Views

/// Wrapper for drag logic
struct DraggableLetterItem: View {
    let letter: DraggableLetter
    var letterSize: CGFloat = 70
    var onDragChanged: (CGPoint) -> Void
    var onDragEnd: (CGPoint, DraggableLetter) -> Void
    /// Optional tap callback. Fires for short taps that don't trigger the
    /// drag gesture (DragGesture's default minimumDistance is 10pt), so a
    /// quick tap on a pool letter can send it to the leftmost empty slot.
    var onTap: ((DraggableLetter) -> Void)? = nil

    @State private var offset: CGSize = .zero
    @State private var isDragging: Bool = false

    private let dragScale: CGFloat = 1.15

    var body: some View {
        LetterView(letter: letter, letterSize: letterSize, isDragging: isDragging)
            .offset(x: offset.width / dragScale, y: offset.height / dragScale)
            .scaleEffect(isDragging ? dragScale : 1.0)
            .shadow(color: .black.opacity(isDragging ? 0.3 : 0.1), radius: isDragging ? 15 : 5, x: 0, y: isDragging ? 8 : 3)
            .zIndex(isDragging ? 1000 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isDragging)
            .onTapGesture {
                onTap?(letter)
            }
            .gesture(
                DragGesture(coordinateSpace: .named("GameArea"))
                    .onChanged { value in
                        if !isDragging {
                            isDragging = true
                            let generator = UIImpactFeedbackGenerator(style: .light)
                            generator.impactOccurred()
                        }

                        // Set offset directly from translation
                        offset = value.translation
                        onDragChanged(value.location)
                    }
                    .onEnded { value in
                        isDragging = false
                        onDragEnd(value.location, letter)
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            offset = .zero
                        }
                    }
            )
    }
}

struct LetterView: View {
    let letter: DraggableLetter
    var letterSize: CGFloat = 70
    var isDragging: Bool = false

    var body: some View {
        ZStack {
            // Background with warm gradient
            RoundedRectangle(cornerRadius: letterSize * 0.21)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "D7CCC8"), Color(hex: "BCAAA4")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            
            // Border
            RoundedRectangle(cornerRadius: letterSize * 0.21)
                .strokeBorder(Color(hex: "8D6E63").opacity(0.8), lineWidth: 2)
            
            // Letter text - dark brown
            Text(letter.text)
                .font(.system(size: letterSize * 0.51, weight: .bold, design: .rounded))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(hex: "3E2723"), Color(hex: "4E342E")],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .frame(width: letterSize, height: letterSize * 1.14)
    }
}

struct SlotBackgroundView: View {
    var isHighlighted: Bool = false
    var hasLetter: Bool = false
    /// The slot guided teaching is pointing the child at next.
    var isTeachingTarget: Bool = false

    @State private var teachGlow = false

    var body: some View {
        ZStack {
            // Background
            RoundedRectangle(cornerRadius: 15)
                .fill(
                    isHighlighted
                    ? Color(hex: "81C784").opacity(0.5) // Lighter green for dark mode
                    : Color(hex: "5D4037").opacity(hasLetter ? 0.3 : 0.6)
                )

            // Border
            RoundedRectangle(cornerRadius: 15)
                .strokeBorder(
                    isHighlighted
                    ? Color(hex: "66BB6A").opacity(0.9)
                    : Color(hex: "A1887F").opacity(0.6),
                    lineWidth: isHighlighted ? 3 : 2
                )

            // Highlight glow effect
            if isHighlighted {
                RoundedRectangle(cornerRadius: 15)
                    .stroke(Color(hex: "81C784").opacity(0.7), lineWidth: 6)
                    .blur(radius: 4)
            }

            // Teaching target glow
            if isTeachingTarget {
                RoundedRectangle(cornerRadius: 15)
                    .stroke(Color(hex: "FFD54F"), lineWidth: 4)
                    .shadow(color: Color(hex: "FFD54F").opacity(0.9), radius: teachGlow ? 12 : 4)
                    .opacity(teachGlow ? 1.0 : 0.5)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                            teachGlow = true
                        }
                    }
            }
        }
        .scaleEffect(isHighlighted || isTeachingTarget ? 1.05 : 1.0)
    }
}

