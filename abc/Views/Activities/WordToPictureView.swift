//
//  WordToPictureView.swift
//  abc
//
//  Hard difficulty: see a word as text, pick the matching picture from 4 options.
//

import SwiftUI

struct WordToPictureView: View {
    @Bindable var exercise: QuizExercise
    var finishCB: (Int) -> Void

    @State private var showSuccess = false
    @State private var shakeIndex: Int? = nil

    private var options: [String] {
        exercise.options ?? []
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if geo.size.width > geo.size.height {
                    landscapeLayout
                } else {
                    portraitLayout
                }

                if showSuccess {
                    SuccessOverlay()
                }
            }
        }
    }

    private var portraitLayout: some View {
        VStack(spacing: 24) {
            Spacer()
            wordCard
            Text("Tap the picture that matches")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.85))
            pictureGrid
            Spacer()
        }
        .padding()
    }

    private var landscapeLayout: some View {
        HStack(spacing: 20) {
            VStack(spacing: 16) {
                Spacer()
                wordCard
                Text("Tap the picture\nthat matches")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                Spacer()
            }
            .frame(maxWidth: .infinity)

            VStack {
                Spacer()
                pictureGrid
                Spacer()
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
    }

    private var wordCard: some View {
        Text((exercise.answer ?? "").uppercased())
            .font(.system(size: 56, weight: .bold, design: .rounded))
            .foregroundStyle(
                LinearGradient(
                    colors: [Color(hex: "FFCC80"), Color(hex: "FFB74D")],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(hex: "4E342E").opacity(0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(Color(hex: "A1887F").opacity(0.6), lineWidth: 2)
            )
            .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
    }

    private var pictureGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
            ForEach(Array(options.enumerated()), id: \.offset) { idx, asset in
                Button {
                    handleSelection(asset, at: idx)
                } label: {
                    pictureCard(asset: asset)
                        .offset(x: shakeIndex == idx ? 10 : 0)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24)
    }

    private func pictureCard(asset: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white)
            Image(asset)
                .resizable()
                .scaledToFit()
                .padding(10)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 140)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color(hex: "A1887F").opacity(0.6), lineWidth: 2)
        )
        .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4)
    }

    private func handleSelection(_ asset: String, at index: Int) {
        if asset == exercise.questionAssetImg {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                showSuccess = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                finishCB(100)
            }
        } else {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.error)
            withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                shakeIndex = index
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.spring(response: 0.15, dampingFraction: 0.2)) {
                    shakeIndex = nil
                }
            }
        }
    }
}
