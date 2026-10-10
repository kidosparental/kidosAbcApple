//
//  common.swift
//  kidosAbcFmwrk
//
//  Created by Ansis Atteka on 11/15/25.
//

import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

let appGroupIdentifier = "group.com.kidosparental.abc" // Use a shared constant for your app group

public func getSavedSelection() -> FamilyActivitySelection? {
    let userDefaults = UserDefaults(suiteName: appGroupIdentifier)
    guard let data = userDefaults?.data(forKey: "rewardActivitySelection") else {
        print("Error: No selection data found in App Group")
        return nil
    }
    
    let decoder = PropertyListDecoder()
    guard let selection = try? decoder.decode(FamilyActivitySelection.self, from: data) else {
        print("Error: Failed to decode FamilyActivitySelection")
        return nil
    }
    
    print("Selection loaded!")
    return selection
}

public func saveSelection(_ newSelection: FamilyActivitySelection) {
    let userDefaults = UserDefaults(suiteName: appGroupIdentifier)
    let encoder = PropertyListEncoder()
    
    guard let data = try? encoder.encode(newSelection) else {
        print("Error: Failed to encode FamilyActivitySelection")
        return
    }
    
    // Save to the shared App Group UserDefaults
    userDefaults?.set(data, forKey: "rewardActivitySelection")
    print("Selection saved!")
}

/// Removes the saved selection from UserDefaults.
public func clearSavedSelection() {
    UserDefaults(suiteName: appGroupIdentifier)?.removeObject(forKey: "rewardActivitySelection")
    print("Cleared saved selection from UserDefaults.")
}

public func applyRestrictions(selection: FamilyActivitySelection) {
    // This is where you would use the 'ManagedSettings' framework
    // to "shield" (block) the selected items.
    
    let store = ManagedSettingsStore()
    
    // Example: Block the selected apps
    store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
    
    // Example: Block the selected categories
    store.shield.applicationCategories = selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
    
    // Example: Block the selected web domains
    store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
}

public func clearAllRestrictions() {
    let store = ManagedSettingsStore()

    store.shield.applications = nil
    store.shield.applicationCategories = nil
    store.shield.webDomains = nil
}


public func startMonitoring(selection: FamilyActivitySelection, durationMinutes: Int) {
    let runAfter = Date()
    // Small lead time before the unlock window opens, then run for the redeemed duration.
    let leadMinutes = 2
    guard let newStartTime = Calendar.current.date(byAdding: .minute, value: leadMinutes, to: runAfter) else {
        return
    }
    guard let newEndTime = Calendar.current.date(byAdding: .minute, value: leadMinutes + durationMinutes, to: runAfter) else {
        return
    }
    let newStartComponents = Calendar.current.dateComponents([.hour, .minute], from: newStartTime)
    let newEndComponents = Calendar.current.dateComponents([.hour, .minute], from: newEndTime)

    
    // 1. Define the Schedule (WHEN)
    // This example runs from 12:00 AM to 11:59:59 PM, every day.
    let schedule = DeviceActivitySchedule(
        intervalStart: newStartComponents,
        intervalEnd: newEndComponents,
        repeats: false
    )

    // 2. Define the Event (WHAT + TIME LIMIT)
    // This event uses the user's selection and sets a
    // time limit (threshold) of 1 hour.
    let event = DeviceActivityEvent(
        applications: selection.applicationTokens,
        categories: selection.categoryTokens,
        webDomains: selection.webDomainTokens,
        threshold: DateComponents(hour: 1) // Set your time limit here
    )
    
    // 3. Start Monitoring
    let center = DeviceActivityCenter()
    do {
        try center.startMonitoring(
            DeviceActivityName("com.kidosparental.abc.activitymonitor"), // The shared name
            during: schedule,
            events: [DeviceActivityEvent.Name("com.kidosparental.abc.activitymonitor"): event] // The event to watch for
        )
        print("Successfully started monitoring")
    } catch {
        print("Error starting monitoring: \(error)")
    }
}
