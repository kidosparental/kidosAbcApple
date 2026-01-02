//
//  ScreenTimeSetupView.swift
//  abc
//
//  Created by Ansis Atteka on 12/29/25.
//

import SwiftUI
import FamilyControls
import kidosAbcFmwrk

/// A reusable view for Screen Time authorization and app selection
/// Can be used in both onboarding and settings contexts
struct ScreenTimeSetupView: View {
    // MARK: - Properties
    @StateObject private var ac: AuthorizationCenter = AuthorizationCenter.shared
    @State private var isChildOrIndividualSheet = false
    @State private var isPickerPresented = false
    @State private var selection = FamilyActivitySelection()
    @State private var isErrorAlertPresented = false
    @State private var errorMessage = ""
    
    // Configuration
    let showAsCard: Bool
    let onAuthorizationChange: (() -> Void)?
    
    // MARK: - Initialization
    
    init(showAsCard: Bool = false, onAuthorizationChange: (() -> Void)? = nil) {
        self.showAsCard = showAsCard
        self.onAuthorizationChange = onAuthorizationChange
    }
    
    // MARK: - Body
    
    var body: some View {
        VStack(spacing: 16) {
            if showAsCard {
                cardContent
            } else {
                listContent
            }
        }
        .familyActivityPicker(
            isPresented: $isPickerPresented,
            selection: $selection
        )
        .onChange(of: selection) { newSelection in
            print("Fun time apps selected:")
            print("- \(newSelection.applicationTokens.count) apps")
            print("- \(newSelection.categoryTokens.count) categories")
            print("- \(newSelection.webDomainTokens.count) websites")
            saveSelection(newSelection)
            applyRestrictions(selection: newSelection)
        }
        .alert("Action Failed", isPresented: $isErrorAlertPresented) {
            Button("OK") { }
        } message: {
            Text(errorMessage)
        }
        .sheet(isPresented: $isChildOrIndividualSheet) {
            ChildOrIndividualView() { member in
                Task {
                    await requestAuthorization(member: member)
                    isChildOrIndividualSheet = false
                    onAuthorizationChange?()
                }
            }
        }
        .onAppear {
            // Load saved selection
            selection = getSavedSelection() ?? FamilyActivitySelection()
        }
    }
    
    // MARK: - Card Content (for Onboarding)
    
    private var cardContent: some View {
        VStack(spacing: 16) {
            // Screen Time Authorization Section
            VStack(alignment: .leading, spacing: 12) {
                Text("Screen Time Access")
                    .font(.headline)
                    .foregroundColor(.white)
                
                if ac.authorizationStatus == .approved {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text("Authorized")
                            .foregroundColor(.white)
                        Spacer()
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.green.opacity(0.2))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.green, lineWidth: 2)
                            )
                    )
                } else {
                    Button {
                        isChildOrIndividualSheet = true
                    } label: {
                        HStack {
                            Image(systemName: "lock.shield.fill")
                                .foregroundStyle(.purple)
                            Text("Authorize Screen Time")
                                .foregroundColor(.white)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.gray)
                        }
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color(red: 0.18, green: 0.18, blue: 0.20))
                        )
                    }
                    .buttonStyle(.plain)
                }
                
                Text("Required to manage app access as rewards")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            .padding(.horizontal)
            
            // Fun Time Apps Selection
            VStack(alignment: .leading, spacing: 12) {
                Text("Fun Time Apps")
                    .font(.headline)
                    .foregroundColor(.white)
                
                Button {
                    if ac.authorizationStatus == .approved {
                        self.selection = getSavedSelection() ?? FamilyActivitySelection()
                        isPickerPresented = true
                    } else {
                        errorMessage = "Please authorize Screen Time access first"
                        isErrorAlertPresented = true
                    }
                } label: {
                    HStack {
                        Image(systemName: "app.badge")
                            .foregroundStyle(.blue)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Select Apps & Websites")
                                .foregroundColor(.white)
                            
                            let count = selection.applicationTokens.count + selection.categoryTokens.count + selection.webDomainTokens.count
                            if count > 0 {
                                Text("\(count) items selected")
                                    .font(.caption)
                                    .foregroundColor(.green)
                            } else {
                                Text("No apps selected yet")
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                        }
                        
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.gray)
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(red: 0.18, green: 0.18, blue: 0.20))
                    )
                }
                .buttonStyle(.plain)
                
                Text("These apps will be blocked until your child earns points")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            .padding(.horizontal)
        }
    }
    
    // MARK: - List Content (for Settings)
    
    private var listContent: some View {
        Group {
            // Section for handling authorization
            Section(
                header: Text("Authorization"),
                footer: Text("You must authorize Apple Screen Time before using these features.")
            ) {
                if ac.authorizationStatus == .approved {
                    Button("Revoke Apple Screen Time access", role: .destructive) {
                        Task {
                            await revokeAuthorization()
                            onAuthorizationChange?()
                        }
                    }
                } else {
                    Button("Authorize Apple Screen Time access") {
                        isChildOrIndividualSheet = true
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
        }
    }
    
    // MARK: - Helper Methods
    
    private func requestAuthorization(member: FamilyControlsMember) async {
        do {
            try await ac.requestAuthorization(for: member)
        } catch {
            print("Failed to request authorization: \(error)")
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isErrorAlertPresented = true
            }
        }
    }
    
    private func revokeAuthorization() async {
        let center = AuthorizationCenter.shared
        
        do {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                center.revokeAuthorization { result in
                    switch result {
                    case .success:
                        continuation.resume(returning: ())
                    case .failure(let error):
                        continuation.resume(throwing: error)
                    }
                }
            }
            
            await MainActor.run {
                clearAllRestrictions()
                clearSavedSelection()
                self.selection = FamilyActivitySelection()
                print("Authorization revoked and all settings cleared.")
            }
        } catch {
            print("Failed to revoke authorization: \(error)")
            await MainActor.run {
                self.errorMessage = "Failed to revoke authorization: \(error.localizedDescription)"
                self.isErrorAlertPresented = true
            }
        }
    }
}

#Preview("Card Style") {
    ZStack {
        Color.black.ignoresSafeArea()
        ScrollView {
            ScreenTimeSetupView(showAsCard: true)
        }
    }
}

#Preview("List Style") {
    NavigationStack {
        List {
            ScreenTimeSetupView(showAsCard: false)
        }
        .navigationTitle("Screen Time Setup")
    }
}
