import SwiftUI

/// The iOS version of Android's `CheckoutActivity`: checks setup, shows the screen, returns the result.
/// A **`ViewModifier`** wraps another view and adds behaviour to it (here: a sheet) ≈ a wrapper composable.
struct CheckoutSheetModifier: ViewModifier {
    /// **`@Binding`**: reads and writes the app's own `@State` ≈ receiving `value` + `onValueChange`.
    @Binding var request: PaymentRequest?
    let onResult: (PaymentResult) -> Void

    /// The checkout currently on screen. Kept separately from `request` so the sheet keeps its content
    /// while it slides away.
    @State private var session: CheckoutSession?
    /// Set by the screen just before it closes. `nil` when the customer swipes the sheet down.
    @State private var pendingResult: PaymentResult?

    /// `content` is the view the modifier is attached to (the app's screen).
    func body(content: Content) -> some View {
        content
            // **`.onChange(of:initial:)`** ≈ `LaunchedEffect(request)`: runs when `request` changes (and once at start).
            .onChange(of: request, initial: true) { _, newRequest in
                guard let newRequest, session == nil else { return }
                start(newRequest)
            }
            // **`.sheet(item:onDismiss:)`** shows a screen on top while `session` isn't nil ≈ starting
            // `CheckoutActivity`; `onDismiss` runs once it's fully closed ≈ the activity-result callback.
            .sheet(item: $session, onDismiss: finish) { session in
                CheckoutRoute(container: session.container, request: session.request) { result in
                    pendingResult = result
                    self.session = nil // closes the sheet; `finish()` runs once it's gone
                }
            }
    }

    private func start(_ request: PaymentRequest) {
        guard let container = PaymentSDK.container else {
            self.request = nil
            onResult(.failed(.init(
                reason: .notInitialized,
                message: "Call PaymentSDK.initialize(config:) before starting checkout."
            )))
            return
        }
        session = CheckoutSession(container: container, request: request)
    }

    /// Runs once the sheet is fully gone, whatever closed it: exactly one result per request.
    private func finish() {
        let result = pendingResult ?? .cancelled
        pendingResult = nil
        request = nil
        onResult(result)
    }
}

/// One checkout on screen. `Identifiable` (has an `id`) so SwiftUI's `.sheet(item:)` can show it.
struct CheckoutSession: Identifiable {
    let id = UUID()
    let container: PaymentSDKContainer
    let request: PaymentRequest
}
