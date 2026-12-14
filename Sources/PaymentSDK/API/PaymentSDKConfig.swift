import Foundation // for `Locale` ≈ `java.util.Locale`

/// How a host app configures PaymentSDK. ≈ Android's `class PaymentSDKConfig`.
///
/// A **`struct`** with a `public init` that has **default arguments**: adding a new property with a default later
/// doesn't break apps written against the old version (Android needs `@JvmOverloads` for that; Swift doesn't).
///
/// Simple-English note on what is NOT here, on purpose (same as Android, good interview talking points):
/// - No merchant ID: the publishable key already says which merchant this is, and the server ties the merchant to
///   each payment intent. If the app sent its own merchant ID, a tampered app could send the money somewhere else.
///   Rule: the app never decides WHO gets paid or HOW MUCH.
/// - No amount: it comes from the payment intent the merchant's backend created (see `PaymentRequest`).
/// - No secret key: refused below. It must live only on the merchant's backend.
/// **`Sendable`** = safe to pass between threads (all properties are immutable values).
public struct PaymentSDKConfig: Sendable {

    /// Shown at the top of the checkout screen, e.g. "Movie Night Tickets".
    public let merchantName: String

    /// Which payment server to talk to. Defaults to the offline sandbox.
    public let environment: PaymentSDKEnvironment

    /// Added in 1.5.0. Your publishable key (`pk_...`). Needed for ``PaymentRequest/forPaymentIntent(clientSecret:)``.
    ///
    /// It is safe to ship in an app: it can only read and pay a payment intent your backend already
    /// created. The secret key (`sk_...`) creates intents and must stay on your backend.
    /// For the sandbox use ``PaymentSDKSandbox/publishableKey``.
    public let publishableKey: String?

    /// Added in 2.0.0. Colors and shapes of the checkout screen, so it matches your app.
    /// Only changes looks, never money. See ``PaymentSDKAppearance``.
    public let appearance: PaymentSDKAppearance

    /// Added in 2.0.0. Language and number format for checkout, e.g. `Locale(identifier: "fr_FR")`.
    /// `nil` = use the phone's language (best default: the customer already chose it).
    /// **`Locale`** ≈ `java.util.Locale`.
    public let locale: Locale?

    /// Added in 2.0.0. Payment methods to SHOW. `nil` = show everything the server allows.
    ///
    /// This is a filter only: checkout shows (server's allowed list) ∩ (this set).
    /// It can hide a method, never add one. See ``PaymentMethodType``.
    /// **`Set<...>`** ≈ Kotlin's `Set<...>`: no duplicates, order doesn't matter.
    public let allowedPaymentMethods: Set<PaymentMethodType>?

    /// Added in 2.1.0. How much the SDK logs. Default: errors only.
    /// Recommended: `.debug` in Debug builds, `.error` in Release. `.debug` also shows the SDK version at the
    /// bottom of checkout, so testers can see which SDK they run.
    public let logLevel: PaymentSDKLogLevel

    /// Added in 2.1.0. Where log lines go. `nil` = Apple's unified log (`os.Logger`, subsystem `com.paymentsdk`).
    /// Pass your own to send SDK lines to Crashlytics, etc. Lines arrive already redacted.
    public let logger: PaymentSDKLogger?

    /// **`init`** ≈ a Kotlin constructor. A struct's `init` must be marked `public` to be usable from apps.
    ///
    /// The new 2.0.0 parameters go at the END, each with a default, so every existing call still compiles:
    /// `PaymentSDKConfig(merchantName: "Shop")` and `PaymentSDKConfig(merchantName:environment:publishableKey:)`.
    public init(
        merchantName: String,
        environment: PaymentSDKEnvironment = .sandbox,
        publishableKey: String? = nil,
        appearance: PaymentSDKAppearance = .default,
        locale: Locale? = nil,
        allowedPaymentMethods: Set<PaymentMethodType>? = nil,
        logLevel: PaymentSDKLogLevel = .error,
        logger: PaymentSDKLogger? = nil
    ) {
        // **`precondition`** ≈ `require(...)`: stops the app with this message if the condition is false.
        // It's for programmer mistakes, found during development.
        precondition(!merchantName.isBlank, "merchantName must not be blank")
        precondition(
            publishableKey == nil || publishableKey!.hasPrefix("pk_"),
            "Use your publishable key (pk_...). A secret key (sk_...) must never be in an app."
        )
        // An empty set would hide every way to pay. `nil` already means "everything the server allows".
        precondition(
            allowedPaymentMethods == nil || !allowedPaymentMethods!.isEmpty,
            "allowedPaymentMethods must not be empty. Pass nil to allow everything the server allows."
        )
        self.merchantName = merchantName
        self.environment = environment
        self.publishableKey = publishableKey
        self.appearance = appearance
        self.locale = locale
        self.allowedPaymentMethods = allowedPaymentMethods
        self.logLevel = logLevel
        self.logger = logger
    }
}

/// **`extension`** adds members to an existing type ≈ Kotlin extension properties/functions.
extension String {
    /// Same as Kotlin's `isBlank()`. `\.isWhitespace` is a **key path** ≈ a property reference like `Char::isWhitespace`.
    var isBlank: Bool { allSatisfy(\.isWhitespace) }
}
