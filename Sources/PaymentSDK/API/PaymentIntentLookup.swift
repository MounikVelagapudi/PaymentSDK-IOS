/// Result of ``PaymentSDK/retrievePaymentIntent(clientSecret:)``. Added in 1.5.0.
/// ≈ Android's `sealed interface PaymentIntentLookup`, shaped like ``PaymentResult``: an enum whose cases hold a struct.
public enum PaymentIntentLookup: Sendable, Hashable {

    /// What the intent asks for, as your backend set it.
    case found(Found)

    case failed(Failed)

    public struct Found: Sendable, Hashable {
        public let orderId: String
        public let amountInCents: Int64
        public let currencyCode: String

        public init(orderId: String, amountInCents: Int64, currencyCode: String) {
            self.orderId = orderId
            self.amountInCents = amountInCents
            self.currencyCode = currencyCode
        }
    }

    /// `code` is stable, so apps can branch on it: "payment_unavailable" (expired, paid or unknown),
    /// "network_unavailable", "not_initialized" or "unknown".
    public struct Failed: Sendable, Hashable {
        public let code: String

        public init(code: String) {
            self.code = code
        }
    }
}

extension PaymentError {
    /// The stable code for ``PaymentIntentLookup/Failed`` ≈ Android's `error.name.lowercase()`.
    var code: String {
        switch self {
        case .cardDeclined: "card_declined"
        case .networkUnavailable: "network_unavailable"
        case .paymentUnavailable: "payment_unavailable"
        case .unknown: "unknown"
        }
    }
}
