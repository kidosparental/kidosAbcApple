import SwiftUI

struct ProtectedLink<Label: View, Destination: View>: View {
    let label: () -> Label
    let destination: () -> Destination

    @State private var showChallenge = false
    @State private var navigate = false

    var body: some View {
        Button {
            showChallenge = true
        } label: {
            label()
        }
        .sheet(isPresented: $showChallenge) {
            ParentChallengeSheet { passed in
                showChallenge = false
                if passed { navigate = true }
            }
            .presentationDetents([.height(260)])
            .presentationDragIndicator(.visible)
        }
        .navigationDestination(isPresented: $navigate) {
            destination()
        }
    }
}

private struct ParentChallengeSheet: View {
    let completion: (Bool) -> Void

    @State private var userAnswer = ""
    @State private var a: Int = Int.random(in: 2...9)
    @State private var b: Int = Int.random(in: 2...9)
    @State private var showError = false
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 8) {
                Text("Solve to Continue")
                    .font(.headline)
                Text("Prove you're a parent by solving this multiplication task.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            TextField("\(a) × \(b) = ?", text: $userAnswer)
                .keyboardType(.numberPad)
                .focused($isFieldFocused)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                .font(.title3)
                .padding(.horizontal)
                .submitLabel(.done)
                .onSubmit(submit)

            if showError {
                Text("Try again")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack(spacing: 12) {
                Button("Cancel", role: .cancel) {
                    completion(false)
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)

                Button("OK", action: submit)
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 20)
        .onAppear {
            // Refresh the problem each time the sheet opens
            a = Int.random(in: 2...9)
            b = Int.random(in: 2...9)
            userAnswer = ""
            showError = false
            // Slight delay so the sheet finishes animating before keyboard appears
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                isFieldFocused = true
            }
        }
    }

    private func submit() {
        if Int(userAnswer) == a * b {
            completion(true)
        } else {
            showError = true
            userAnswer = ""
            isFieldFocused = true
        }
    }
}
