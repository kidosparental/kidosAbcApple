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

    /// Posted by the HUD's hint (lightbulb) button in MainView. The active
    /// typing activity responds by offering/revealing the next hint. The
    /// button lives in the HUD so it lines up with the settings gear, but the
    /// hint state belongs to the activity views.
    static let hintRequested = Notification.Name("hintRequested")

    /// Posted by a typing activity when guided teaching takes over, so the
    /// HUD can hide the hint button (the whole word is ghosted during
    /// teaching, so hints are meaningless).
    static let teachingDidStart = Notification.Name("teachingDidStart")

    /// Posted by a typing activity when a word hits its SECOND teaching
    /// escalation — inline teaching didn't stick, so MainView should present
    /// the guided mini-lesson instead. The notification object is the
    /// QuizExercise; MainView only responds when it matches the exercise it
    /// is currently serving.
    static let lessonSuggested = Notification.Name("lessonSuggested")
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

            AutoFocusedNumberField(
                text: $userAnswer,
                placeholder: "\(a) × \(b) = ?"
            )
            .frame(height: 44)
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
        .onAppear {
            // Refresh the problem each time the sheet opens. The number pad
            // is summoned by `AutoFocusedNumberField` the moment its UIKit
            // text field is attached to a window, so it animates up
            // alongside the sheet — no SwiftUI focus delay.
            a = Int.random(in: 2...9)
            b = Int.random(in: 2...9)
            userAnswer = ""
            showError = false
        }
    }

    private func submit() {
        if Int(userAnswer) == a * b {
            completion(true)
        } else {
            showError = true
            userAnswer = ""
        }
    }
}

/// A `UITextField`-backed number-pad field that becomes first responder the
/// instant it lands in a window. Bypasses SwiftUI's `@FocusState` timing so
/// the keyboard can rise in sync with the parent sheet's presentation
/// animation instead of after it.
private struct AutoFocusedNumberField: UIViewRepresentable {
    @Binding var text: String
    var placeholder: String

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextField {
        let field = AutoFocusUITextField()
        field.placeholder = placeholder
        field.keyboardType = .numberPad
        field.font = .preferredFont(forTextStyle: .title1)
        field.textAlignment = .center
        field.borderStyle = .roundedRect
        field.delegate = context.coordinator
        field.addTarget(
            context.coordinator,
            action: #selector(Coordinator.editingChanged(_:)),
            for: .editingChanged
        )
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        if uiView.text != text { uiView.text = text }
        if uiView.placeholder != placeholder { uiView.placeholder = placeholder }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: AutoFocusedNumberField
        init(_ parent: AutoFocusedNumberField) { self.parent = parent }

        @objc func editingChanged(_ textField: UITextField) {
            parent.text = textField.text ?? ""
        }
    }
}

private final class AutoFocusUITextField: UITextField {
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { _ = becomeFirstResponder() }
    }
}
