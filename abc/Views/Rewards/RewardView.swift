//
//  RewardView.swift
//
//  Created by Ansis Atteka on 10/18/25.
//

import SwiftUI
import DeviceActivity
import FamilyControls
import ManagedSettings

import kidosAbcFmwrk

struct RewardView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @AppStorage("points") private var points: Int = 2500
    
    @State private var showingConfirmation = false
    @State private var selectedRedemption: RedemptionOption?
    @State private var showingError = false
    @State private var errorMessage = ""
    
    // MARK: - Redemption Options
    private let redemptionOptions = [
        RedemptionOption(
            id: "quick-break",
            title: "Quick Break",
            duration: "15 Minutes",
            durationMinutes: 15,
            cost: 900,
            icon: "cup.and.saucer.fill",
            gradient: LinearGradient(
                colors: [.orange, .yellow],
                startPoint: .leading,
                endPoint: .trailing
            )
        ),
        RedemptionOption(
            id: "deep-dive",
            title: "Deep Dive",
            duration: "30 Minutes",
            durationMinutes: 30,
            cost: 1800,
            icon: "gamecontroller.fill",
            gradient: LinearGradient(
                colors: [Color(hex: "FF4500"), Color(hex: "C71585")],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
    ]
    
    var body: some View {
        ZStack {
            // 1. Background: Warm Radial Gradient
            RadialGradient(
                gradient: Gradient(colors: [SleepTheme.backgroundTop, SleepTheme.backgroundBottom]),
                center: .center,
                startRadius: 2,
                endRadius: 650
            )
            .ignoresSafeArea()
            
            // 2. Ambient Warm Glow
            Circle()
                .fill(SleepTheme.accentPrimary.opacity(0.08))
                .frame(width: 300, height: 300)
                .blur(radius: 80)
                .offset(y: -200)
            
            // 3. Main Content Container
            VStack(spacing: 0) {
                
                // --- Header (Always on Top) ---
                HStack {
                    // Points Badge
                    HStack(spacing: 6) {
                        Image(systemName: "star.fill")
                            .foregroundColor(.orange) // Warm accent
                        Text("\(points)")
                            .font(.system(.headline, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(SleepTheme.textPrimary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.3), radius: 5)
                    
                    Spacer()
                    
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(SleepTheme.textPrimary.opacity(0.8))
                            .padding(10)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal)
                .padding(.top, 10)
                .padding(.bottom, 10) // Add breathing room below header
                
                // --- Dynamic Layout (Hero + Cards) ---
                // If Landscape (compact height): Use HStack. If Portrait: Use VStack.
                let layout = verticalSizeClass == .compact ? AnyLayout(HStackLayout(alignment: .center, spacing: 40)) : AnyLayout(VStackLayout(spacing: 20))
                
                layout {
                    // A. Hero Section
                    VStack(spacing: 20) {
                        ZStack {
                            // Outer Ring
                            Circle()
                                .stroke(SleepTheme.warmGradient, lineWidth: 3)
                                .frame(width: 110, height: 110)
                                .shadow(color: SleepTheme.accentPrimary.opacity(0.3), radius: 15, x: 0, y: 0)
                            
                            // Icon
                            Image(systemName: "gamecontroller")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 55)
                                .foregroundStyle(SleepTheme.warmGradient)
                                .shadow(color: .orange.opacity(0.3), radius: 5)
                        }
                        
                        VStack(spacing: 8) {
                            Text("Reward Store")
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .foregroundStyle(SleepTheme.textPrimary)
                                .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 2)
                            
                            Text("Redeem your hard-earned points.")
                                .font(.subheadline)
                                .multilineTextAlignment(.center)
                                .foregroundColor(SleepTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true) // Prevents truncation
                        }
                    }
                    .padding(.top, verticalSizeClass == .compact ? 0 : 10)
                    // In landscape, keep Hero width constrained so cards have room
                    .frame(maxWidth: verticalSizeClass == .compact ? 250 : .infinity)
                    
                    // B. Redemption Cards
                    ScrollView {
                        VStack(spacing: 16) {
                            ForEach(redemptionOptions) { option in
                                RedemptionCard(
                                    option: option,
                                    userPoints: points
                                ) {
                                    selectedRedemption = option
                                    showingConfirmation = true
                                }
                            }
                            
                            // Extra padding at bottom so last card isn't hidden by safe area
                            Spacer().frame(height: 20)
                        }
                        .padding(.horizontal)
                        .padding(.top, 10)
                    }
                    .scrollIndicators(.hidden)
                }
                
                // Spacer used only in Portrait to push content up if needed,
                // but in Landscape we want the view to fill height.
                if verticalSizeClass != .compact {
                    Spacer()
                }
            }
        }
        .confirmationDialog(
            "Redeem Reward",
            isPresented: $showingConfirmation,
            presenting: selectedRedemption
        ) { option in
            Button("Redeem \(option.cost) points") {
                handleRedemption(option: option)
            }
            Button("Cancel", role: .cancel) {}
        } message: { option in
            Text("Are you sure you want to redeem \(option.title) for \(option.duration)?")
        }
        .alert("Error", isPresented: $showingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }
    
    // MARK: - Logic
    private func handleRedemption(option: RedemptionOption) {
        guard points >= option.cost else {
            errorMessage = "Not enough points to redeem this reward."
            showingError = true
            return
        }
        
        guard let selection = getSavedSelection() else {
            errorMessage = "No app selection found. Please configure your rewards first."
            showingError = true
            return
        }
        
        // Haptic Feedback
        let impactMed = UIImpactFeedbackGenerator(style: .medium)
        impactMed.impactOccurred()
        
        withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
            points -= option.cost
        }
        
        clearAllRestrictions()
        startMonitoring(selection: selection, durationMinutes: option.durationMinutes)
        
        // Provide success feedback
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let successGenerator = UINotificationFeedbackGenerator()
            successGenerator.notificationOccurred(.success)
        }
    }
}

// MARK: - Redemption Option Model
struct RedemptionOption: Identifiable {
    let id: String
    let title: String
    let duration: String
    let durationMinutes: Int
    let cost: Int
    let icon: String
    let gradient: LinearGradient
}

// MARK: - Modern Card Component
struct RedemptionCard: View {
    let option: RedemptionOption
    let userPoints: Int
    let action: () -> Void
    
    private var isAffordable: Bool {
        userPoints >= option.cost
    }
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 15) {
                // Icon Box
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(option.gradient.opacity(isAffordable ? 0.2 : 0.1))
                        .frame(width: 60, height: 60)
                    
                    Image(systemName: option.icon)
                        .font(.system(size: 24))
                        .foregroundStyle(isAffordable ? option.gradient : LinearGradient(colors: [SleepTheme.textSecondary], startPoint: .top, endPoint: .bottom))
                }
                
                // Text Details
                VStack(alignment: .leading, spacing: 4) {
                    Text(option.title)
                        .font(.system(.headline, design: .rounded))
                        .foregroundColor(isAffordable ? SleepTheme.textPrimary : SleepTheme.textSecondary)
                    
                    Text(option.duration)
                        .font(.caption)
                        .foregroundColor(SleepTheme.textSecondary)
                }
                
                Spacer()
                
                // Price Button Look
                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 2) {
                        Image(systemName: "star.circle.fill")
                            .font(.caption2)
                        Text("\(option.cost)")
                            .fontWeight(.bold)
                    }
                    .foregroundColor(isAffordable ? .orange : SleepTheme.textSecondary.opacity(0.5))
                    
                    if !isAffordable {
                        Text("Locked")
                            .font(.caption2)
                            .foregroundColor(SleepTheme.textSecondary)
                    }
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(
                    Capsule()
                        .fill(isAffordable ? Color.orange.opacity(0.1) : Color.clear)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(isAffordable ? Color.orange.opacity(0.3) : Color.gray.opacity(0.3), lineWidth: 1)
                )
            }
            .padding(16)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(Color.white.opacity(0.05), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.2), radius: 10, x: 0, y: 5)
            .scaleEffect(isAffordable ? 1.0 : 0.98)
            .opacity(isAffordable ? 1.0 : 0.6)
        }
        .disabled(!isAffordable)
        .buttonStyle(BouncyButtonStyle())
        .accessibilityLabel("\(option.title), \(option.duration), costs \(option.cost) points")
        .accessibilityHint(isAffordable ? "Double tap to redeem" : "Not enough points")
    }
}

// MARK: - Animations
struct BouncyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Extensions
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
