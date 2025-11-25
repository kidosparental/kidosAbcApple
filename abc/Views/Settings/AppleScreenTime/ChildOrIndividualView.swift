//
//  ChildOrIndividualView.swift
//  abc
//
//  Created by Ansis Atteka on 11/19/25.
//
import SwiftUI
import FamilyControls


struct ChildOrIndividualView: View {
    // 2. State to track selected plan
    @State private var selectedPlan: FamilyControlsMember = .child
    @Environment(\.dismiss) var dismiss
    
    // Custom Colors to match the screenshot
    let darkBackground = Color(red: 0.11, green: 0.11, blue: 0.12) // Almost black
    let cardBackground = Color(red: 0.18, green: 0.18, blue: 0.20) // Dark Gray
    let activeBlue = Color(red: 0.2, green: 0.55, blue: 0.95) // iOS Blue
    let action : (_: FamilyControlsMember) -> Void
    
    var body: some View {
        ZStack {
            // Main Background
            darkBackground.ignoresSafeArea()
            
            VStack(spacing: 20) {
                
                // --- Header Section ---
                HStack {
                    Spacer()
                    Button(action: {
                        dismiss()
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .padding(8)
                            .background(Color.white.opacity(0.1)) // Circle background
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal)
                
                Spacer()
                    .frame(height: 10)
                
                // --- App Icon & Title ---
                VStack(spacing: 16) {
                    // Placeholder for the App Icon
                    ZStack {
                        RoundedRectangle(cornerRadius: 22)
                            .fill(Color.blue.opacity(0.3))
                            .frame(width: 100, height: 100)
                            .overlay(
                                RoundedRectangle(cornerRadius: 22)
                                    .stroke(Color.yellow, lineWidth: 2)
                            )
                        
                        Image(systemName: "book.fill") // Placeholder icon
                            .resizable()
                            .scaledToFit()
                            .frame(width: 50)
                            .foregroundColor(.yellow)
                    }
                    .shadow(radius: 10)
                    
                    Text("Authorize Apple Screentime Access")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.white)
                }
                
                Spacer()
                
                // --- Subscription Cards ---
                VStack(spacing: 16) {
                    CardView(
                        member: .child,
                        title: "Set up as Child Device",
                        subtitle: "This tamper-proof mode prevents the child from uninstalling the app without your consent. However, it will not work unless you have added your child's iCloud account to your Family",
                        isSelected: selectedPlan == .child,
                        activeColor: activeBlue,
                        cardColor: cardBackground
                    ) {
                        selectedPlan = .child
                    }
                    
                    CardView(
                        member: .individual,
                        title: "Set up as Independent Device",
                        subtitle: "Use this mode on a parent's device, or if you can prevent your child from deleting this app through other means.",
                        isSelected: selectedPlan == .individual,
                        activeColor: activeBlue,
                        cardColor: cardBackground
                    ) {
                        selectedPlan = .individual
                    }
                }
                
                // --- Footer Section ---
                VStack(spacing: 16) {
                    Button(action: {
                        if selectedPlan == .child {
                            action(.child)
                        } else {
                            action(.individual)
                        }
                    }) {
                        Text("Next")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 55)
                            .background(activeBlue)
                            .cornerRadius(30)
                    }
                }
                .padding(.top, 10)
                
            }
            .padding()
        }
    }
}

struct CardView: View {
    let member: FamilyControlsMember
    let title: String
    let subtitle: String
    let isSelected: Bool
    let activeColor: Color
    let cardColor: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.headline)
                            .foregroundColor(.white)
                    }
                    
                    Spacer()
                    
                    // Radio Button Logic
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .resizable()
                        .frame(width: 24, height: 24)
                        .foregroundColor(isSelected ? activeColor : .gray)
                        .background(Color.white.clipShape(Circle()).padding(2)) // White background for checkmark
                }
                
                Divider()
                    .background(Color.gray.opacity(0.5))
                
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.gray)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding()
            .background(cardColor)
            .cornerRadius(20)
            // Border logic: Blue if selected, transparent if not
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(isSelected ? activeColor : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle()) // Removes default button click effect
    }
}
