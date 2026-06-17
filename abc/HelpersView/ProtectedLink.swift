import SwiftUI

struct ProtectedLink<Label: View, Destination: View>: View {
    let label: () -> Label
    let destination: () -> Destination

    @State private var showChallenge = false
    @State private var navigate = false

    var body: some View {
        Button {
            // Dismiss any keyboard already showing (e.g. typing exercise) so the
            // number pad doesn't fight with the previous keyboard.
            UIApplication.shared.sendAction(
                #selector(UIResponder.resignFirstResponder),
                to: nil, from: nil, for: nil
            )
            showChallenge = true
        } label: {
            label()
        }
        .sheet(isPresented: $showChallenge) {
            ParentChallengeSheet { passed in
                showChallenge = false
                if passed { navigate = true }
            }
            .presentationDetents([.height(420)])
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
        VStack(spacing: 28) {
            VStack(spacing: 10) {
                Text("Solve to Continue")
                    .font(.title2.bold())
                Text("Prove you're a parent by solving this multiplication task.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            TextField("\(a) × \(b) = ?", text: $userAnswer)
                .keyboardType(.numberPad)
                .focused($isFieldFocused)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                .font(.title)
                .padding(.horizontal)

            if showError {
                Text("Try again")
                    .font(.callout)
                    .foregroundStyle(.red)
            }

            HStack(spacing: 16) {
                Button(role: .cancel) {
                    completion(false)
                } label: {
                    Text("Cancel")
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                Button(action: submit) {
                    Text("OK")
                        .font(.title3.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 28)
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
