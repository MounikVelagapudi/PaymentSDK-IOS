/// Test helpers for ``PaymentSDKEnvironment/sandbox``. Added in 1.5.0. ≈ Android's `object PaymentSDKSandbox`.
///
/// In production your backend creates payment intents by calling `POST /v1/payment_intents` with its
/// SECRET key. The sandbox has no server, so these functions play that backend call instead.
/// Only use them from a fake backend type, never from real app code: real apps must not hold a secret key.
public enum PaymentSDKSandbox {

    /// The sandbox publishable key. Goes in ``PaymentSDKConfig/publishableKey``.
    public static let publishableKey = "pk_test_sandbox"

    /// The sandbox secret key. Only a (fake) backend should ever hold this.
    public static let secretKey = "sk_test_sandbox"

    /// Like `POST /v1/payment_intents`. Returns the intent, including the client secret for your app.
    public static func createPaymentIntent(
        secretKey: String,
        orderId: String,
        amountInCents: Int64,
        currencyCode: String = "USD"
    ) -> SandboxPaymentIntent {
        requireSecretKey(secretKey)
        precondition(!orderId.isBlank, "orderId must not be blank")
        precondition(amountInCents > 0, "amountInCents must be greater than 0")
        precondition(
            currencyCode.count == 3 && currencyCode.allSatisfy { $0.isASCII && $0.isUppercase },
            "currencyCode must be a 3-letter ISO 4217 code"
        )
        let intent = SandboxIntentStore.shared.create(orderId: orderId, amountInCents: amountInCents, currency: currencyCode)
        return SandboxPaymentIntent(intent, includeClientSecret: true)
    }

    /// Like `GET /v1/payment_intents/{id}`: what your backend calls to check an intent really was paid.
    public static func retrievePaymentIntent(secretKey: String, paymentIntentId: String) -> SandboxPaymentIntent? {
        requireSecretKey(secretKey)
        return SandboxIntentStore.shared.byId(paymentIntentId).map { SandboxPaymentIntent($0, includeClientSecret: false) }
    }

    private static func requireSecretKey(_ secretKey: String) {
        precondition(secretKey == Self.secretKey, "Invalid sandbox secret key")
    }
}

/// A payment intent as the merchant's backend sees it. ≈ Android's `class SandboxPaymentIntent`.
public struct SandboxPaymentIntent: Sendable, Hashable {
    public let id: String
    /// Only set right after creation. Pass it to the app; don't store or log it.
    public let clientSecret: String?
    public let orderId: String
    public let amountInCents: Int64
    public let currencyCode: String
    public let status: PaymentIntentStatus
    /// Set once paid.
    public let transactionId: String?
    public let cardLast4: String?

    /// `internal` init ≈ Android's `internal constructor`: only the SDK makes these.
    init(_ intent: SandboxIntentStore.Intent, includeClientSecret: Bool) {
        id = intent.id
        clientSecret = includeClientSecret ? intent.clientSecret : nil
        orderId = intent.orderId
        amountInCents = intent.amountInCents
        currencyCode = intent.currency
        status = intent.succeeded ? .succeeded : .requiresPayment
        transactionId = intent.transactionId
        cardLast4 = intent.cardLast4
    }
}

/// Keeps the client secret out of logs and `dump()` ≈ Android's overridden `toString()`.
extension SandboxPaymentIntent: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "SandboxPaymentIntent(id=\(id), orderId=\(orderId), status=\(status))" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: ["description": description]) }
}

public enum PaymentIntentStatus: Sendable, Hashable {
    case requiresPayment, succeeded
}
