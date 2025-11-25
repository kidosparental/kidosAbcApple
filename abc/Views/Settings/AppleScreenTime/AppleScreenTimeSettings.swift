//
//  AppleScreenTimeSettings.swift
//  abc
//
//  Created by Ansis Atteka on 10/18/25.
//

import SwiftUI
import FamilyControls
import ManagedSettings
import DeviceActivity

import kidosAbcFmwrk

struct AppleScreenTimeSettings: View {
    // MARK: - State Properties
    @StateObject var ac: AuthorizationCenter = AuthorizationCenter.shared

    @State private var authStatus: AuthorizationStatus = .notDetermined
    @State private var isIndividualOrChildSheet: Bool = false
    @State private var isPickerPresented: Bool = false
    @State private var selection = FamilyActivitySelection()
    
    @State private var isErrorAlertPresented: Bool = false
    @State private var errorMessage: String = ""
    @State private var activities: [String] = []
    
    // MARK: - Constants
    private let store = ManagedSettingsStore()

    // MARK: - Body
    
    var body: some View {
        NavigationStack {
            List {
                // Section for handling authorization
                Section(
                    header: Text("Authorization"),
                    footer: Text("You must authorize Apple Screen Time before using these features.")
                ){
                    if ac.authorizationStatus == .approved {
                        Button("Revoke Apple Screen Time access", role: .destructive) {
                            Task {
                                // 2. Finished TODO with full revocation and cleanup logic
                                await revokeAuthorization()
                            }
                        }
                    } else {
                        Button("Authorize Apple Screen Time access") {
                            isIndividualOrChildSheet = true
                        }
                    }
                }
                
                // Section for selecting content
                Section(
                    header: Text("Rewarded Content"),
                    footer: Text("The content you select will be blocked by default. It can be unblocked by your child when your child earns and redeems points.")
                ) {
                    Button("Select Apps & Websites") {
                        // Load the previously saved selection before showing the picker
                        self.selection = getSavedSelection() ?? FamilyActivitySelection()
                        self.isPickerPresented = true
                    }
                }
                .disabled(ac.authorizationStatus != .approved)
                
                Section(
                    header: Text("Device Activity Monitors")
                ) {
                    ForEach(activities, id: \.self) { activity in
                        Text(activity)

                    }
                }
            }
            .navigationTitle("Screen Time Setup")
            .familyActivityPicker(
                isPresented: $isPickerPresented,
                selection: $selection
            )
            .onAppear {
                checkDeviceActivityMonitors()
            }
            // 3. Updated onChange to use the explicit `newSelection` parameter
            .onChange(of: selection) { newSelection in
                // This block runs whenever the user finishes making a new selection
                print("Selection updated:")
                print("- \(newSelection.applicationTokens.count) apps")
                print("- \(newSelection.categoryTokens.count) categories")
                print("- \(newSelection.webDomainTokens.count) websites")
                
                // Save the new selection to UserDefaults
                saveSelection(newSelection)
                
                // Immediately apply the restrictions to block the selected content
                applyRestrictions(selection: newSelection)
            }
            .alert("Action Failed", isPresented: $isErrorAlertPresented) {
                Button("OK") { }
            } message: {
                Text(errorMessage)
            }
            .sheet(isPresented: $isIndividualOrChildSheet) {
                ChildOrIndividualView() { member in
                    Task {
                        await requestAuthorization(member: member)
                        isIndividualOrChildSheet = false
                    }
                }

            }
        }
    }
    
    // MARK: - Authorization Methods
    
    /// Computes a user-friendly string for the current authorization status.
    private var authorizationStatusText: String {
        switch authStatus {
        case .notDetermined:
            return "Not Determined"
        case .denied:
            return "Denied"
        case .approved:
            return "Approved"
        @unknown default:
            return "Unknown"
        }
    }
    

    private func checkDeviceActivityMonitors() {
        let center = DeviceActivityCenter()
        self.activities = center.activities.map { $0.rawValue }
    }

    /// Asynchronously requests authorization from the user.
    private func requestAuthorization(member: FamilyControlsMember) async {
        let center = AuthorizationCenter.shared
        do {
            // Request authorization for the individual (self)
            try await center.requestAuthorization(for: member)

        } catch {
            // Handle errors (e.g., user denies, capability missing)
            print("Failed to request authorization: \(error)")
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isErrorAlertPresented = true
            }
        }
    }
    
    /// Asynchronously revokes authorization and clears all associated settings.
        private func revokeAuthorization() async {
            let center = AuthorizationCenter.shared
            
            do {
                // 1. Revoke the authorization using the completion handler
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    center.revokeAuthorization { result in
                        switch result {
                        case .success:
                            // Report success to the continuation
                            continuation.resume(returning: ())
                        case .failure(let error):
                            // Report the error to the continuation
                            continuation.resume(throwing: error)
                        }
                    }
                }
                
                // 2. Update state and clear settings on the main thread (runs on success)
                await MainActor.run {
                    // Update the authorization status
                    self.authStatus = center.authorizationStatus
                    
                    // Clear any active restrictions
                    clearAllRestrictions()
                    
                    // Clear the saved selection from UserDefaults
                    clearSavedSelection()
                    
                    // Reset the local selection state variable
                    self.selection = FamilyActivitySelection()
                    
                    print("Authorization revoked and all settings cleared.")
                }
            } catch {
                // Handle any errors from the continuation (e.g., revocation failed)
                print("Failed to revoke authorization: \(error)")
                await MainActor.run {
                    self.errorMessage = "Failed to revoke authorization: \(error.localizedDescription)"
                    self.isErrorAlertPresented = true
                    // Even on failure, update the status just in case it changed
                }
            }
        }
}

#Preview {
    AppleScreenTimeSettings()
}
