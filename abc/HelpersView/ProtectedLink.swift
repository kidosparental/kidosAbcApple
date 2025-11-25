import SwiftUI

struct ProtectedLink<Label: View, Destination: View>: View {
    let label: () -> Label
    let destination: () -> Destination

    @State private var showChallenge = false
    @State private var navigate = false
    @State private var userAnswer = ""

    private let a = Int.random(in: 2...9)
    private let b = Int.random(in: 2...9)

    var body: some View {
        Button {
            showChallenge = true
        } label: {
            label()
        }
        .alert("Solve to Continue", isPresented: $showChallenge) {
            TextField("\(a) × \(b) = ?", text: $userAnswer)
                .keyboardType(.numberPad)
            Button("OK") {
                if Int(userAnswer) == a * b {
                    navigate = true
                }
            }
            .onAppear {
                userAnswer = ""
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Prove you're parent by solving this multiplication task.")
        }
        // 👇 Attach the navigation destination
        .navigationDestination(isPresented: $navigate) {
            destination()
        }
    }
}
