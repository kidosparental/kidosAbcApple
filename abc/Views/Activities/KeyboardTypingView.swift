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
    @State private var imageData: Data?
    
    // Success state
    @State private var showSuccess = false
    
    // Keyboard focus
    @FocusState private var isTextFieldFocused: Bool
    
    // Shake animation for incorrect attempts
    @State private var shakeOffset: CGFloat = 0
    @State private var wrongAttempts = 0
    
    // Adaptive sizing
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
            .onChange(of: typedText) { oldValue, newValue in
                handleTextChange(newValue)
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
        
        if verticalSizeClass == .compact {
            // Landscape: Letters are on the right side
            let imageWidth = size.width * 0.4
            let layoutSpacing: CGFloat = 30
            let sideMargin: CGFloat = 40
            availableWidth = size.width - imageWidth - layoutSpacing - sideMargin
        } else {
            // Portrait: Letters span full width
            let horizontalPadding: CGFloat = 40
            availableWidth = size.width - (horizontalPadding * 2)
        }
        
        let containerPadding: CGFloat = 40
        let spacing: CGFloat = 12
        let totalSpacing = spacing * CGFloat(letterCount - 1)
        let effectiveWidth = availableWidth - containerPadding - totalSpacing
        
        let idealSize = effectiveWidth / CGFloat(letterCount)
        
        let minSize: CGFloat = 45
        let maxSize: CGFloat = 80
        letterSize = min(max(idealSize, minSize), maxSize)
    }

    // MARK: - Layouts
    
    // 📱 Portrait: Everything stacked vertically
    func portraitLayout(size: CGSize) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                // Image with speaker button
                VStack(spacing: 8) {
                    KidosImage(data: $imageData)
                        .frame(maxHeight: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
                    
                    // Speaker button below image - only show if languageCode is present
                    if exercise.languageCode != nil {
                        SpeakerButton {
                            speakWord()
                        }
                    }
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

    // MARK: - Child Views
    
    private var typingArea: some View {
        VStack(spacing: 20) {
            // Letter slots showing typed letters
            HStack(spacing: 12) {
                ForEach(0..<targetWord.count, id: \.self) { index in
                    LetterSlotView(
                        letter: index < typedText.count ? String(typedText[typedText.index(typedText.startIndex, offsetBy: index)]) : nil,
                        letterSize: letterSize,
                        isActive: index == typedText.count
                    )
                }
            }
            .offset(x: shakeOffset)
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(hex: "4E342E").opacity(0.6))
                    .shadow(color: .black.opacity(0.3), radius: 15, x: 0, y: 8)
            )
            .onTapGesture {
                isTextFieldFocused = true
            }
            
            // Show keyboard prompt if not focused and no text typed
            if !isTextFieldFocused && typedText.isEmpty {
                Button {
                    isTextFieldFocused = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "keyboard")
                            .font(.title3)
                        Text("Tap to Type")
                            .font(.headline)
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(
                            colors: [Color.blue, Color.blue.opacity(0.8)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .clipShape(Capsule())
                    .shadow(color: .blue.opacity(0.4), radius: 10, x: 0, y: 5)
                }
                .transition(.scale.combined(with: .opacity))
            }
            
            // Hidden text field for keyboard input
            TextField("", text: $typedText)
                .textInputAutocapitalization(.characters)
                .disableAutocorrection(true)
                .focused($isTextFieldFocused)
                .opacity(0)
                .frame(width: 0, height: 0)
        }
    }
    
    // MARK: - Game Logic
    
    private func setupGame() {
        targetWord = (exercise.answer ?? "").uppercased()
        typedText = ""
        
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
                imageData = nil
            }
        } else {
            imageData = nil
        }
    }
    
    private func handleTextChange(_ newValue: String) {
        // Convert to uppercase and limit to target word length
        let uppercased = newValue.uppercased()
        
        // Only allow letters
        let filtered = String(uppercased.filter { $0.isLetter })
        
        // Limit to target word length
        if filtered.count > targetWord.count {
            typedText = String(filtered.prefix(targetWord.count))
        } else {
            typedText = filtered
        }
        
        // Check answer when complete
        if typedText.count == targetWord.count {
            checkAnswer()
        }
    }

    private func checkAnswer() {
        if typedText == targetWord {
            // Success haptic
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            
            // Remove keyboard focus only on success
            isTextFieldFocused = false
            
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                showSuccess = true
            }
            
            // Delay callback to show success animation
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                finishCB(100)
            }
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
            
            // Clear typed text after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation {
                    typedText = ""
                }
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
