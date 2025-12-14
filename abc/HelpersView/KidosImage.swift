//
//  KidosImage.swift
//  abc
//
//  Created by Ansis Atteka on 10/13/25.
//

import SwiftUI
import AVFoundation

struct KidosImage: View {
    @Binding var data: Data?
    var showSpeaker: Bool = false
    var onSpeakerTap: (() -> Void)?
    
    // For exercise-based loading
    var exercise: QuizExercise?
    @State private var internalData: Data?
    
    @State private var speechSynthesizer = AVSpeechSynthesizer()
    
    init(data: Binding<Data?>, showSpeaker: Bool = false, onSpeakerTap: (() -> Void)? = nil) {
        self._data = data
        self.showSpeaker = showSpeaker
        self.onSpeakerTap = onSpeakerTap
        self.exercise = nil
        self._internalData = State(initialValue: nil)
    }
    
    init(exercise: QuizExercise) {
        self._data = .constant(nil)
        self.exercise = exercise
        self.showSpeaker = true
        self.onSpeakerTap = nil
        self._internalData = State(initialValue: nil)
    }
    
    // Use internal data when exercise is provided, otherwise use binding
    private var displayData: Data? {
        exercise != nil ? internalData : data
    }
    
    private var assetName: String? {
        exercise?.questionAssetImg
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if let data = displayData {
#if canImport(UIKit)
                Image(uiImage: UIImage(data: data)!)
                    .resizable()
                    .scaledToFit()
                
#elseif canImport(AppKit)
                Image(nsImage: NSImage(data: data)!)
                    .resizable()
                    .scaledToFit()
                    .frame(minHeight: 300, maxHeight: 300)
#endif
            } else {
                Image(systemName: "photo")
                    .resizable()
                    .scaledToFit()
            }
            
            if showSpeaker {
                if let action = onSpeakerTap {
                    SpeakerButton(action: action)
                        .padding(12)
                } else if exercise != nil {
                    SpeakerButton(action: speakWord)
                        .padding(12)
                }
            }
        }
        .onAppear {
            if let assetName = assetName {
                loadImageData(from: assetName)
            }
        }
    }
    
    // MARK: - Image Loading
    private func loadImageData(from assetName: String) {
        // Try to load from bundle using asset name
        var imageLoaded = false
        
#if canImport(UIKit)
        if let image = UIImage(named: assetName) {
            internalData = image.pngData()
            imageLoaded = true
        }
#elseif canImport(AppKit)
        if let image = NSImage(named: assetName) {
            internalData = image.tiffRepresentation
            imageLoaded = true
        }
#endif
        
        // If not found in bundle, try loading as a file from document directory
        if !imageLoaded {
            if let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                let fileURL = documentsDirectory.appendingPathComponent(assetName)
                if let imageData = try? Data(contentsOf: fileURL) {
                    internalData = imageData
                } else {
                    internalData = nil
                }
            } else {
                internalData = nil
            }
        }
    }
    
    // MARK: - Text to Speech
    private func speakWord() {
        guard let exercise = exercise else { return }
        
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
#if canImport(UIKit)
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
#endif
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


