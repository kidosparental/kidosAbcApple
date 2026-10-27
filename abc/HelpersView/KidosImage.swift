//
//  KidosImage.swift
//  abc
//
//  Created by Ansis Atteka on 10/13/25.
//

import SwiftUI
import AVFoundation

struct KidosImage: View {
    var exercise: QuizExercise
    var questionFormat: QuestionFormat
    /// Scales the speaker button so it shrinks/grows with the image it sits on.
    /// 1.0 = default size, 0.5 = half size, etc.
    var speakerScale: CGFloat = 1.0
    /// Challenge serves hide the picture so the word is audio-only. The card
    /// frame stays (a big ❓ instead) so the layout doesn't collapse and the
    /// speaker button keeps its home.
    var hidePicture: Bool = false
    @State private var imageData: Data?
    @State private var speechSynthesizer = AVSpeechSynthesizer()
    @AppStorage("showPictureGlobal") private var showPictureGlobal: Bool = true
    @AppStorage("showSpeakerGlobal") private var showSpeakerGlobal: Bool = true

    init(exercise: QuizExercise, questionFormat: QuestionFormat, speakerScale: CGFloat = 1.0, hidePicture: Bool = false) {
        self.exercise = exercise
        self.questionFormat = questionFormat
        self.speakerScale = speakerScale
        self.hidePicture = hidePicture
    }
    
    private var assetName: String? {
        exercise.questionAssetImg
    }

    // Show speaker if explicitly enabled OR if we have a picture + answer to read aloud.
    // Globally gated by the user's Show Speaker Button setting.
    private var shouldShowSpeaker: Bool {
        guard showSpeakerGlobal else { return false }
        if questionFormat.showSpeaker { return true }
        return exercise.questionAssetImg != nil && (exercise.answer?.isEmpty == false)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if showPictureGlobal {
                Group {
                    if hidePicture {
                        Text("❓")
                            .font(.system(size: 140))
                            .minimumScaleFactor(0.25)
                            .lineLimit(1)
                            .padding(24)
                            .background(Color.white)
                    } else if let emoji = assetName.flatMap(EmojiVocabulary.emoji(fromPicture:)) {
                        // "emoji:🦊" sentinel — render the emoji in the same
                        // rounded white frame a real picture would get.
                        Text(emoji)
                            .font(.system(size: 140))
                            .minimumScaleFactor(0.25)
                            .lineLimit(1)
                            .padding(24)
                            .background(Color.white)
                    } else if let data = imageData {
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
                }
                // Apply the rounded corners directly to the image content so the
                // visible image always has rounded edges — even when the outer
                // frame is larger than the image (letterboxed) and the parent's
                // .clipShape only rounds the empty frame, not the picture itself.
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }

            if shouldShowSpeaker {
                SpeakerButton(action: speakWord, scale: speakerScale)
                    .padding(12 * speakerScale)
            }
        }
        .onAppear {
            if !hidePicture, let assetName = assetName,
               EmojiVocabulary.emoji(fromPicture: assetName) == nil {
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
            imageData = image.pngData()
            imageLoaded = true
        }
#elseif canImport(AppKit)
        if let image = NSImage(named: assetName) {
            imageData = image.tiffRepresentation
            imageLoaded = true
        }
#endif
        
        // If not found in bundle, try loading as a file from document directory
        if !imageLoaded {
            if let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                let fileURL = documentsDirectory.appendingPathComponent(assetName)
                if let imageData = try? Data(contentsOf: fileURL) {
                    self.imageData = imageData
                } else {
                    self.imageData = nil
                }
            } else {
                self.imageData = nil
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
#if canImport(UIKit)
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
#endif
    }
}

// MARK: - Speaker Button
struct SpeakerButton: View {
    let action: () -> Void
    var scale: CGFloat = 1.0
    @State private var isPressed = false

    private var diameter: CGFloat { 56 * scale }
    private var iconSize: CGFloat { 24 * scale }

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
                    .frame(width: diameter, height: diameter)

                // Border
                Circle()
                    .strokeBorder(Color(hex: "FF9800").opacity(0.6), lineWidth: 2)
                    .frame(width: diameter, height: diameter)

                // Speaker icon
                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: iconSize))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(hex: "3E2723"), Color(hex: "5D4037")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
            .scaleEffect(isPressed ? 0.9 : 1.0)
            .shadow(color: .black.opacity(0.4), radius: 8 * scale, x: 0, y: 4 * scale)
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
