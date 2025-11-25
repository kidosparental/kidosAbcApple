//
//  ShieldConfigurationExtension.swift
//  shieldConfiguration
//
//  Created by Ansis Atteka on 11/16/25.
//

import ManagedSettings
import ManagedSettingsUI
import UIKit

class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    
    // MARK: - 1. Theme Definition
    
    // Background: Deep, warm coffee brown
    private let deepBrownBackground = UIColor(red: 0.23, green: 0.18, blue: 0.18, alpha: 1.0)
    
    // Text Color: Warm Creme / Off-white
    private let cremeText = UIColor(red: 0.96, green: 0.95, blue: 0.88, alpha: 1.0)
    
    // Button Color: A lighter, caramel/tan brown
    private let caramelAccent = UIColor(red: 0.76, green: 0.60, blue: 0.42, alpha: 1.0)

    
    // MARK: - 2. Overrides
    
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        let appName = application.localizedDisplayName ?? "This app"
        return commonConfiguration(titleText: "\(appName) needs a break")
    }
    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        let categoryName = category.localizedDisplayName ?? "These apps"
        return commonConfiguration(titleText: "\(categoryName) are paused")
    }
    
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        let domainName = webDomain.domain ?? "This website"
        return commonConfiguration(titleText: "\(domainName) is restricted")
    }
    
    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        let categoryName = category.localizedDisplayName ?? "This category"
        return commonConfiguration(titleText: "\(categoryName) is paused")
    }
    
    // MARK: - 3. Shared Configuration Logic
    
    private func commonConfiguration(titleText: String) -> ShieldConfiguration {
            
        // ICON: Using your logo
        let icon = UIImage(named: "logo")
        
        // TITLE: Use the warm Creme color
        let title = ShieldConfiguration.Label(
            text: titleText,
            color: cremeText
        )
        
        // SUBTITLE: Explains the situation gently
        let subtitle = ShieldConfiguration.Label(
            text: "Open Kidos Abc Typing app to earn points.",
            color: cremeText.withAlphaComponent(0.8) // Slightly transparent
        )
        
        // PRIMARY BUTTON: The "Gamified" Positive Action
        let primaryButtonLabel = ShieldConfiguration.Label(
            text: "Close",
            color: deepBrownBackground // Dark text on light button is easier to read
        )
        
        
        return ShieldConfiguration(
            backgroundColor: deepBrownBackground, // Applied the correct brown
            icon: icon,
            title: title,
            subtitle: subtitle,
            primaryButtonLabel: primaryButtonLabel,
            primaryButtonBackgroundColor: caramelAccent, // Applied the correct caramel
            secondaryButtonLabel: nil
        )
    }
}
