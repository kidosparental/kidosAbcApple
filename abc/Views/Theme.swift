//
//  Theme.swift
//  abc
//
//  Created by Ansis Atteka on 11/20/25.
//

import Foundation
import SwiftUI

// MARK: - Sleep Theme Configuration
// Centralized "Warm" colors to reduce blue light emission
struct SleepTheme {
    static let backgroundTop = Color(hex: "2C2420") // Deep Warm Brown/Charcoal
    static let backgroundBottom = Color.black
    static let accentPrimary = Color.orange
    static let accentSecondary = Color(hex: "FF8C00") // Dark Orange
    static let textPrimary = Color(hex: "F5F5DC") // Beige/Cream (easier on eyes than pure white)
    static let textSecondary = Color(hex: "A89F91") // Warm Gray
    
    static let warmGradient = LinearGradient(
        colors: [Color.orange, Color.red.opacity(0.8)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    static let soothingGradient = LinearGradient(
        colors: [Color(hex: "D2691E"), Color(hex: "8B4513")], // Chocolate/SaddleBrown
        startPoint: .leading,
        endPoint: .trailing
    )
}
