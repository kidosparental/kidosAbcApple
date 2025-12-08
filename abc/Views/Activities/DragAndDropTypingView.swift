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
    var finishCB: (Int) -> Void

    @Environment(\.verticalSizeClass) var verticalSizeClass

    // MARK: - State Properties
    @State private var allLetters: [DraggableLetter] = []
    @State private var slots: [DraggableLetter?] = []
    @State private var targetWord = ""
    @State private var imageData: Data?
    
    // Stores the screen location (frame) of every slot
    @State private var dropZones: [Int: CGRect] = [:]
    
    // Track which slot is being hovered over
    @State private var hoveredSlotIndex: Int?
    
    // Track current drag location
    @State private var currentDragLocation: CGPoint?
    
    // Success state
    @State private var showSuccess = false
    
    // Adaptive letter sizing
    @State private var letterSize: CGFloat = 70
    
    // Text-to-speech
    private let speechSynthesizer = AVSpeechSynthesizer()

    // MARK: - View Body
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Background gradient - warm brown tones
                LinearGradient(
                    colors: [Color(hex: "3E2723"), Color(hex: "1B0000")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                // Main content - use width/height ratio for better iPad landscape detection
                if geo.size.width > geo.size.height {
                    landscapeLayout(size: geo.size)
                } else {
                    portraitLayout(size: geo.size)
                }
                
                // Success overlay
                if showSuccess {
                    SuccessOverlay()
                }
            }
            .coordinateSpace(name: "GameArea")
            .onPreferenceChange(DropZonePreferenceKey.self) { preferences in
                self.dropZones = preferences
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
                
                KidosImage(data: $imageData)
                    .frame(height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
                
                Spacer()
                
                // Speaker button to the right
                if exercise.languageCode != nil {
                    VStack {
                        SpeakerButton {
                            speakWord()
                        }
                        Spacer()
                    }
                    .frame(height: 150)
                }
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
                
                KidosImage(data: $imageData)
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: size.width * 0.5, maxHeight: size.height * 0.85)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .shadow(color: .black.opacity(0.5), radius: 15, x: 0, y: 8)
                
                // Speaker button below image - only show if languageCode is present
                if exercise.languageCode != nil {
                    SpeakerButton {
                        speakWord()
                    }
                    .padding(.top, 8)
                }
                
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
        HStack(spacing: 12) {
            ForEach(0..<slots.count, id: \.self) { index in
                ZStack {
                    // The Visual Slot Background
                    SlotBackgroundView(
                        isHighlighted: hoveredSlotIndex == index,
                        hasLetter: slots[index] != nil
                    )
                    .background(GeometryReader { geo in
                        Color.clear.preference(
                            key: DropZonePreferenceKey.self,
                            value: [index: geo.frame(in: .named("GameArea"))]
                        )
                    })
                    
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
        
        // Load image data from asset name
        if let assetName = exercise.questionAssetImg {
            loadImageData(from: assetName)
        }
    }
    
    private func loadImageData(from assetName: String) {
        // Try to load from bundle using asset name
        if let image = UIImage(named: assetName) {
            imageData = image.pngData()
        }
        // If not found in bundle, try loading as a file from document directory
        else if let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let fileURL = documentsDirectory.appendingPathComponent(assetName)
            if let data = try? Data(contentsOf: fileURL) {
                imageData = data
            } else {
                // If still not found, set to nil (will show placeholder)
                imageData = nil
            }
        } else {
            imageData = nil
        }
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

    private func checkAnswer() {
        let currentWord = slots.compactMap { $0?.text }.joined()
        
        guard currentWord.count == targetWord.count else {
            return
        }

        if currentWord == targetWord {
            // Success haptic
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                showSuccess = true
            }
            
            // Delay callback to show success animation
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                finishCB(100)
            }
        }
    }
    
    // MARK: - Text to Speech
    private func speakWord() {
        // Stop any ongoing speech
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
        
        // Create utterance with the answer
        guard let answer = exercise.answer else { return }
        
        let utterance = AVSpeechUtterance(string: answer)
        
        // Use the exercise's languageCode if available, otherwise default to en-US
        let language = exercise.languageCode ?? "en-US"
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = 0.4 // Slower speed for children
        utterance.pitchMultiplier = 1.1 // Slightly higher pitch
        utterance.volume = 1.0
        
        // Speak
        speechSynthesizer.speak(utterance)
        
        // Haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }
}

// MARK: - Component Views

/// Wrapper for drag logic
struct DraggableLetterItem: View {
    let letter: DraggableLetter
    var letterSize: CGFloat = 70
    var onDragChanged: (CGPoint) -> Void
    var onDragEnd: (CGPoint, DraggableLetter) -> Void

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
        }
        .scaleEffect(isHighlighted ? 1.05 : 1.0)
    }
}

// MARK: - Success Overlay
struct SuccessOverlay: View {
    @State private var scale: CGFloat = 0.5
    @State private var opacity: Double = 0
    
    var body: some View {
        ZStack {
            // Semi-transparent dark background
            Color.black.opacity(0.7)
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                // Success icon
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(hex: "81C784"), Color(hex: "66BB6A")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: Color(hex: "66BB6A").opacity(0.5), radius: 20)
                
                Text("Great Job!")
                    .font(.system(size: 48,   weight: .bold, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(hex: "FFCC80"), Color(hex: "FFB74D")],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .shadow(color: Color(hex: "FF9800").opacity(0.5), radius: 10)
            }
            .scaleEffect(scale)
            .opacity(opacity)
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) {
                scale = 1.0
                opacity = 1.0
            }
        }
    }
}

// MARK: - Speaker Button
struct SpeakerButton: View {
    let action: () -> Void
    @State private var isPressed = false
    
    var body: some View {
        Button(action: {
            action()
        }) {
            ZStack {
                // Background circle
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "FFCC80"), Color(hex: "FFB74D")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 56, height: 56)
                
                // Border
                Circle()
                    .strokeBorder(Color(hex: "FF9800").opacity(0.6), lineWidth: 2)
                    .frame(width: 56, height: 56)
                
                // Speaker icon
                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(hex: "3E2723"), Color(hex: "5D4037")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
            .scaleEffect(isPressed ? 0.9 : 1.0)
            .shadow(color: .black.opacity(0.4), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
    }
}
