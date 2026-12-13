import PaymentSDK // ≈ `import com.paymentsdk.api.*`: only the SDK's `public` API is visible here
import SwiftUI

/// **`@main`** marks where the app starts ≈ the launcher `Activity` in `AndroidManifest.xml`.
/// **`App`** describes the whole app ≈ your `Application` class + `setContent` in `MainActivity`.
@main struct PaymentSDKExampleApp: App {

    /// Runs once when the app starts ≈ `SampleApplication.onCreate()`.
    init() {
        // Integration step 1 of 2: set up PaymentSDK once, when the app starts.
        // The publishable key (`pk_...`) tells the payment server WHICH merchant is calling. The server refuses
        // card numbers from callers without one, so every real app passes it ≈ Android's `publishableKey = ...`.
        PaymentSDK.initialize(config: PaymentSDKConfig(
            merchantName: "Movie Night Tickets",
            publishableKey: PaymentSDKSandbox.publishableKey
        ))
    }

    /// **`Scene`** / **`WindowGroup`**: the app's window, showing `ContentView` ≈ `setContent { TicketCheckoutScreen() }`.
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
