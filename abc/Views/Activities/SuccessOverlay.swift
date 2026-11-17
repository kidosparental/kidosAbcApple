//
//  SuccessOverlay.swift
//  abc
//
//  Created by Ansis Atteka on 12/13/25.
//

import SwiftUI


struct SuccessOverlay: View {
    /// Points this word actually earned (possibly reduced by hints).
    var earnedPoints: Int = 0
    /// The full, no-hints reward — used to style the earned amount: full
    /// points get a big gold "+N", a reduced reward renders smaller and
    /// muted so even a non-reader can tell they got less than usual.
    var basePoints: Int = 0
    /// Called when the user taps the green continue button.
    var onNext: () -> Void = {}

    @State private var scale: CGFloat = 0.5
    @State private var contentOpacity: Double = 0
    @State private var dimProgress: Double = 0 // 0 = no dim, 1 = fully dim
    @State private var buttonGlow: Double = 0 // 0 = subtle, 1 = bright glow
    /// Rolls from 0 up to `earnedPoints` shortly after the overlay appears.
    @State private var shownPoints: Int = 0
    @State private var pointsScale: CGFloat = 0.3

    private var isReducedReward: Bool { earnedPoints > 0 && earnedPoints < basePoints }

    /// Force every window in the active scenes to end editing. Used to keep
    /// the typing keyboard from sneaking back up while the congrats screen is
    /// showing — the system keyboard renders in its own window above SwiftUI,
    /// so this is the only reliable way to push it down.
    private func dismissAllKeyboards() {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .forEach { $0.endEditing(true) }
    }

    var body: some View {
        ZStack {
            // Radial gradient: clear at the checkmark, fading to dark at the edges.
            // Driven by `dimProgress` so the screen darkens in lockstep with the
            // button getting brighter.
            RadialGradient(
                gradient: Gradient(stops: [
                    .init(color: Color.black.opacity(0.45 * dimProgress), location: 0.0),
                    .init(color: Color.black.opacity(0.75 * dimProgress), location: 0.5),
                    .init(color: Color.black.opacity(1.0 * dimProgress), location: 1.0)
                ]),
                center: .center,
                startRadius: 40,
                endRadius: 600
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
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

                // Earned points — rolls up from 0 so the gain is impossible
                // to miss. Full reward = big and gold; hint-reduced reward =
                // smaller and muted, a size/color cue readable without words.
                if earnedPoints > 0 {
                    HStack(spacing: 8) {
                        Image(systemName: "star.fill")
                            .foregroundStyle(isReducedReward ? Color(hex: "BCAAA4") : .yellow)
                        Text("+\(shownPoints)")
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(shownPoints)))
                    }
                    .font(.system(size: isReducedReward ? 30 : 44, weight: .bold, design: .rounded))
                    .foregroundStyle(
                        isReducedReward
                        ? LinearGradient(
                            colors: [Color(hex: "BCAAA4"), Color(hex: "A1887F")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        : LinearGradient(
                            colors: [Color(hex: "FFD54F"), Color(hex: "FFB300")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(
                        color: (isReducedReward ? Color.clear : Color(hex: "FFB300").opacity(0.6)),
                        radius: 12
                    )
                    .scaleEffect(pointsScale)
                }

                Text("Great Job!")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(hex: "FFCC80"), Color(hex: "FFB74D")],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .shadow(color: Color(hex: "FF9800").opacity(0.5), radius: 10)

                // Bright "Next Exercise" button — its glow ramps up in sync
                // with the dimming so it appears to brighten against the
                // darkening background.
                nextButton
            }
            .scaleEffect(scale)
            .opacity(contentOpacity)
        }
        // Absorb taps across the whole screen so they don't pass through to
        // the underlying typing area (whose tap gesture would otherwise
        // re-focus the hidden TextField and re-summon the keyboard).
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            // Tap anywhere on the dim to forcibly close any lingering keyboard.
            dismissAllKeyboards()
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) {
                scale = 1.0
                contentOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 0.7)) {
                dimProgress = 1.0
                buttonGlow = 1.0
            }
            // Pop the "+N" in, then roll the number up from 0.
            withAnimation(.spring(response: 0.5, dampingFraction: 0.55).delay(0.25)) {
                pointsScale = 1.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                withAnimation(.easeOut(duration: 0.8)) {
                    shownPoints = earnedPoints
                }
            }
            // Hammer the keyboard down at three moments: right away, after the
            // overlay's appearance animation starts, and after SwiftUI has had
            // a chance to re-evaluate @FocusState. This catches the cases
            // where one of them gets preempted by SwiftUI's render cycle.
            dismissAllKeyboards()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                dismissAllKeyboards()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                dismissAllKeyboards()
            }
        }
    }

    private var nextButton: some View {
        Button(action: onNext) {
            HStack(spacing: 10) {
                Text("Next Exercise")
                    .fontWeight(.bold)
                Image(systemName: "play.fill")
            }
            // Geometry matches KidosActionButtonStyle; the animated glow
            // background below is this button's intentional celebration twist.
            .font(.title3)
            .foregroundColor(.white)
            .padding(.vertical, 15)
            .padding(.horizontal, 30)
            .background(
                LinearGradient(
                    colors: [
                        // Brighter green than the regular button
                        Color(hex: "A5D6A7").opacity(0.6 + 0.4 * buttonGlow),
                        Color(hex: "66BB6A")
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(Capsule())
            // Glow grows as the rest of the screen darkens
            .shadow(color: Color(hex: "81C784").opacity(0.9 * buttonGlow), radius: 22 * buttonGlow)
            .shadow(color: Color(hex: "66BB6A").opacity(0.5), radius: 8, x: 0, y: 4)
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.5 * buttonGlow), lineWidth: 2)
            )
        }
        .padding(.top, 8)
    }
}


#Preview("Full reward") {
    SuccessOverlay(earnedPoints: 50, basePoints: 50)
}

#Preview("Hint-reduced reward") {
    SuccessOverlay(earnedPoints: 12, basePoints: 50)
}
