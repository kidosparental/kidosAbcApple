//
//  KidosImage.swift
//  abc
//
//  Created by Ansis Atteka on 10/13/25.
//

import SwiftUI

struct KidosImage: View {
    @Binding var data: Data?
    var showSpeaker: Bool = false
    var onSpeakerTap: (() -> Void)?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if let data = data {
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
            
            //if showSpeaker, let action = onSpeakerTap {
                SpeakerButton(action: {})
                    .padding(12)
            //}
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


