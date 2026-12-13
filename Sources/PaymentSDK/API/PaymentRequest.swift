/// What the host app wants to charge. ≈ Android's `class PaymentRequest`.
///
/// Two ways to make one:
/// - ``forPaymentIntent(clientSecret:)`` (recommended, 1.5.0+): your backend creates a payment intent with its
///   secret key and fixes the amount; the app only passes on the client secret. A tampered app can't change the price.
/// - The old `PaymentRequest(orderId:amountInCents:currencyCode:)` init, where the app decides the amount. Deprecated.
///
/// Money is always a whole number of the smallest currency unit (cents) as **`Int64`** (≈ `Long`),
/// never a `Double`, so there are no rounding errors.
/// **`Hashable`** ≈ `equals()` + `hashCode()`; SwiftUI needs it to notice when the request changes.
public struct PaymentRequest: Sendable, Hashable {

    /// The host app's own order id. Comes back in ``PaymentResult/Success/orderId``.
    /// Empty for ``forPaymentIntent(clientSecret:)`` requests: the intent holds it.
    public let orderId: String

    /// Amount in the smallest currency unit, e.g. 1250 = $12.50. 0 for ``forPaymentIntent(clientSecret:)`` requests.
    public let amountInCents: Int64

    /// ISO 4217 code, e.g. "USD". Empty for ``forPaymentIntent(clientSecret:)`` requests.
    public let currencyCode: String

    /// `internal`: host apps can't read it back, so it can't end up in their logs by accident.
    let clientSecret: String?

    /// **`private init`** ≈ Kotlin's `private constructor`: only this type can call it.
    private init(orderId: String, amountInCents: Int64, currencyCode: String, clientSecret: String?) {
        self.orderId = orderId
        self.amountInCents = amountInCents
        self.currencyCode = currencyCode
        self.clientSecret = clientSecret
    }

    /// ≈ the deprecated constructor + `init { require(...) }` block on Android.
    /// **`@available(*, deprecated, ...)`** ≈ `@Deprecated(...)`: still works, but Xcode shows a warning.
    @available(*, deprecated, message: "The app shouldn't decide the amount. Have your backend create a payment intent and use PaymentRequest.forPaymentIntent(clientSecret:).")
    public init(orderId: String, amountInCents: Int64, currencyCode: String = "USD") {
        precondition(!orderId.isBlank, "orderId must not be blank")
        precondition(amountInCents > 0, "amountInCents must be greater than 0")
        precondition(currencyCode.count == 3, "currencyCode must be a 3-letter ISO 4217 code")
        self.init(orderId: orderId, amountInCents: amountInCents, currencyCode: currencyCode, clientSecret: nil)
    }

    /// Pay a payment intent your backend created. Added in 1.5.0. ≈ `PaymentRequest.forPaymentIntent(clientSecret)`.
    ///
    /// Checkout loads the amount, currency and order id from the server, so the result's
    /// ``PaymentResult/Success/orderId`` is the order id your backend gave the intent.
    public static func forPaymentIntent(clientSecret: String) -> PaymentRequest {
        precondition(clientSecret.contains("_secret_"), "That doesn't look like a client secret (pi_..._secret_...)")
        return PaymentRequest(orderId: "", amountInCents: 0, currencyCode: "", clientSecret: clientSecret)
    }
}

/// The client secret lets anyone holding the publishable key pay this intent: keep it out of logs.
/// ≈ Android's overridden `toString()`. **`CustomReflectable`** also hides it from `dump()`.
extension PaymentRequest: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String {
        if let clientSecret {
            "PaymentRequest(paymentIntent=\(clientSecret.components(separatedBy: "_secret_")[0]))"
        } else {
            "PaymentRequest(orderId=\(orderId), amountInCents=\(amountInCents), currencyCode=\(currencyCode))"
        }
    }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: ["description": description]) }
}
