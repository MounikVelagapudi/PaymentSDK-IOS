import os

/// Entry point of the PaymentSDK SDK. ≈ Android's `object PaymentSDK`.
///
/// **`public`**: visible to apps that `import PaymentSDK` (everything without it is `internal`, SDK-only).
/// An **`enum` with no cases** can't be created, so it's only a home for `static` members ≈ a Kotlin `object`.
///
/// Call ``initialize(config:)`` once, when the app starts (for example in your `App`'s `init`).
public enum PaymentSDK {

    /// The SDK version. Sent to the server with every request, which helps support teams.
    /// **`static let`** ≈ `const val VERSION` in an `object`.
    public static let version = "2.1.0"

    /// `true` once ``initialize(config:)`` has been called.
    /// A computed **`static var`** with only a getter ≈ `val isInitialized: Boolean get() = ...`.
    public static var isInitialized: Bool { container != nil }

    /// Sets up PaymentSDK. Safe to call more than once; the latest `config` wins.
    /// (No `context` parameter: iOS has no `Context`, the SDK reaches what it needs directly.)
    public static func initialize(config: PaymentSDKConfig) {
        let container = PaymentSDKContainer(config: config)
        state.withLock { $0 = container }
        container.log.info(
            "PaymentSDK \(version) initialized, environment=\(container.environmentName), log level=\(container.log.level)"
        )
    }

    /// Headless API: reads a payment intent without opening checkout, e.g. to show "You'll pay $17.98"
    /// in your own cart. Added in 1.5.0. ≈ Android's `suspend fun retrievePaymentIntent(clientSecret)`.
    ///
    /// It runs the same use case as the checkout screen, so the UI SDK and the headless SDK can't drift apart.
    /// Headless never takes card numbers: card entry stays inside the SDK's checkout screen.
    public static func retrievePaymentIntent(clientSecret: String) async -> PaymentIntentLookup {
        guard let container else { return .failed(.init(code: "not_initialized")) }
        switch await container.loadPaymentIntent(clientSecret: clientSecret) {
        case .success(let intent):
            return .found(.init(orderId: intent.orderId, amountInCents: intent.amountInCents, currencyCode: intent.currencyCode))
        case .failure(let error):
            return .failed(.init(code: error.code))
        }
    }

    /// The SDK's objects, or `nil` before ``initialize(config:)``. `internal`: host apps never see it.
    static var container: PaymentSDKContainer? { state.withLock { $0 } }

    /// **`OSAllocatedUnfairLock`**: a small lock around one value, so `initialize` and `container` are safe from
    /// any thread ≈ Android's `@Volatile` (or a `synchronized` block). `withLock { }` ≈ `synchronized(lock) { }`.
    private static let state = OSAllocatedUnfairLock<PaymentSDKContainer?>(initialState: nil)
}
