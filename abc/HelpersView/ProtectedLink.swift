import SwiftUI

extension Notification.Name {
    /// Posted right before the parent challenge sheet opens so other views
    /// (notably KeyboardTypingView) can drop their @FocusState before the
    /// challenge swaps in a number pad — otherwise the typing keyboard pops
    /// back up when the user returns from settings.
    static let protectedLinkOpened = Notification.Name("protectedLinkOpened")

    /// Posted after the parent challenge sheet is dismissed without advancing
    /// (cancel) OR after the user navigates back from the protected
    /// destination. Lets the typing view re-focus its hidden TextField so the
    /// keyboard pops back automatically.
    static let protectedLinkClosed = Notification.Name("protectedLinkClosed")

    /// Posted when an activity reports a correct answer, so any focused field
    /// can drop focus. Without this, taps on the SuccessOverlay would pass
    /// through to the typing area's tap-to-focus gesture and re-summon the
    /// keyboard.
    static let activityDidSucceed = Notification.Name("activityDidSucceed")
}

struct ProtectedLink<Label: View, Destination: View>: View {
    let label: () -> Label
    let destination: () -> Destination

    @State private var showChallenge = false
    @State private var navigate = false

    var body: some View {
        Button {
            // Let any focused field elsewhere in the app clear its focus state
            // before we present the challenge sheet (and its number pad).
            NotificationCenter.default.post(name: .protectedLinkOpened, object: nil)
            // Walk every window and force end editing — more reliable than
            // sendAction(resignFirstResponder) for SwiftUI-hosted fields.
            UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }
                .forEach { $0.endEditing(true) }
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
        .onChange(of: showChallenge) { _, isShowing in
            // Sheet was dismissed without advancing (cancel / swipe down).
            // Defer the check on `navigate` because when the user *passes*,
            // `showChallenge = false` and `navigate = true` happen in the
            // same closure — .onChange fires between them, so a synchronous
            // read of `navigate` would still be false and incorrectly post
            // the closed notification (causing the typing keyboard to pop
            // back up just as the user transitions to settings).
            guard !isShowing else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                if !navigate {
                    NotificationCenter.default.post(name: .protectedLinkClosed, object: nil)
                }
            }
        }
        .onChange(of: navigate) { _, isNavigating in
            // User popped back from the protected destination (e.g. settings).
            if !isNavigating {
                NotificationCenter.default.post(name: .protectedLinkClosed, object: nil)
            }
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Tapping anywhere on the sheet (except the answer field & buttons)
        // forces any *other* keyboard (e.g. a leftover QWERTY from the typing
        // activity) to dismiss, then re-focuses the number pad.
        .contentShape(Rectangle())
        .onTapGesture {
            dismissAllKeyboards()
            isFieldFocused = true
        }
        .onAppear {
            // Refresh the problem each time the sheet opens
            a = Int.random(in: 2...9)
            b = Int.random(in: 2...9)
            userAnswer = ""
            showError = false
            // Make extra sure no leftover keyboard from the previous screen is
            // still up before our number pad takes over.
            dismissAllKeyboards()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                dismissAllKeyboards()
            }
            // Slight delay so the sheet finishes animating before keyboard appears
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                isFieldFocused = true
            }
        }
    }

    /// Walk every window in every active scene and ask it to end editing.
    /// More reliable than `sendAction(resignFirstResponder)` for SwiftUI-
    /// hosted text fields.
    private func dismissAllKeyboards() {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .forEach { $0.endEditing(true) }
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
