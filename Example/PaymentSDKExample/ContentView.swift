import PaymentSDK
import SwiftUI

/// Pretends to be a partner team's app: it only uses PaymentSDK's public API.
/// ≈ Android's `TicketCheckoutScreen` composable in the sample's `MainActivity`.
struct ContentView: View {

    /// **`@State`** ≈ `rememberSaveable { mutableStateOf(...) }`: state owned by this screen; changing it redraws.
    /// Setting `paymentRequest` opens checkout ≈ `checkout.launch(request)`.
    @State private var paymentRequest: PaymentRequest?
    @State private var lastResult = "No payment yet"
    @State private var useLocalServer = false
    /// Shows the 2.0.0 appearance + locale options: purple, dark, rounder corners, French number format.
    @State private var useBrandTheme = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("2 movie tickets")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("Total: $25.00")

                // **`Toggle`** ≈ a `Row` with `Text` + `Switch`. `$useLocalServer` is a **`Binding`**: the switch
                // reads and writes the state directly ≈ `checked = useLocalServer, onCheckedChange = { useLocalServer = it }`.
                Toggle("Use local server (./gradlew :server:run)", isOn: $useLocalServer)
                Toggle("Brand theme (purple, dark, French format)", isOn: $useBrandTheme)

                Button {
                    // `Int(Date.now.timeIntervalSince1970 * 1000)` ≈ `System.currentTimeMillis()`.
                    paymentRequest = PaymentRequest(orderId: "order-\(Int(Date.now.timeIntervalSince1970 * 1000))", amountInCents: 2500)
                } label: {
                    Text("Pay with PaymentSDK").frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)

                Text(lastResult)

                Text("""
                    Sandbox test cards (any future expiry, any 3-digit CVV):
                    4242 4242 4242 4242: approved
                    4000 0000 0000 0002: declined
                    4000 0000 0000 0119: first response lost, retry is safe
                    """)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        // Re-initialize the SDK whenever a switch changes ≈ `LaunchedEffect(useLocalServer, useBrandTheme) { ... }`.
        .onChange(of: useLocalServer) { reinitializeSDK() }
        .onChange(of: useBrandTheme) { reinitializeSDK() }
        // Integration step 2 of 2: show checkout and handle the result ≈ `rememberPaymentSDKCheckout { result -> }`.
        .paymentSDKCheckout(request: $paymentRequest) { result in
            lastResult = describe(result)
        }
    }

    private func reinitializeSDK() {
        // The iOS Simulator shares the Mac's network, so the server is at `localhost` (the Android emulator uses 10.0.2.2).
        let environment: PaymentSDKEnvironment = useLocalServer
            ? .remote(baseURL: URL(string: "http://localhost:8080/")!)
            : .sandbox
        // Same key in both modes: the local server needs it (it answers 401 without one), and the offline
        // sandbox accepts it too. Swift's **named arguments** (`publishableKey:`) ≈ Kotlin named arguments.
        PaymentSDK.initialize(config: PaymentSDKConfig(
            merchantName: "Movie Night Tickets",
            environment: environment,
            publishableKey: PaymentSDKSandbox.publishableKey,
            // 2.0.0: looks and language only. They never change the amount or who gets paid.
            appearance: useBrandTheme
                ? PaymentSDKAppearance(colorMode: .dark, primaryColorRGB: 0x6200EE, cornerRadius: 14)
                : .default,
            locale: useBrandTheme ? Locale(identifier: "fr_FR") : nil
        ))
    }

    /// `switch` over the result ≈ `when (result) { is PaymentResult.Success -> ... }`.
    private func describe(_ result: PaymentResult) -> String {
        switch result {
        case .success(let payment):
            "Paid with card •••• \(payment.cardLast4)\nYou earned \(payment.creditsEarned) credits!\nTransaction: \(payment.transactionId)"
        // Added in SDK 2.0.0. Never offer "pay again" here: the first payment may still go through.
        case .processing(let processing):
            "Payment processing for \(processing.orderId). We'll confirm it shortly."
        case .cancelled:
            "Checkout cancelled"
        case .failed(let failure):
            "Checkout failed (\(failure.reason)): \(failure.message)"
        }
    }
}

/// **`#Preview`** ≈ `@Preview`: shows this screen in Xcode's canvas.
#Preview {
    ContentView()
}
