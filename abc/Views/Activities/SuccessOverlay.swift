//
//  SuccessOverlay.swift
//  abc
//
//  Created by Ansis Atteka on 12/13/25.
//

import SwiftUI


struct SuccessOverlay: View {
    @State private var scale: CGFloat = 0.5
    @State private var opacity: Double = 0
    
    var body: some View {
        ZStack {
            // Radial gradient: clear at the checkmark, fading to dark at the edges
            RadialGradient(
                gradient: Gradient(stops: [
                    .init(color: Color.black.opacity(0.45), location: 0.0),
                    .init(color: Color.black.opacity(0.75), location: 0.5),
                    .init(color: Color.black.opacity(1.0), location: 1.0)
                ]),
                center: .center,
                startRadius: 40,
                endRadius: 600
            )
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


#Preview {
    SuccessOverlay()
}
