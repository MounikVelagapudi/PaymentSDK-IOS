/// A stand-in for the real card, issued by the payment server.
/// After tokenizing, we work only with this token, never the card number again.
struct CardToken: Sendable, Equatable {
    let value: String
    let last4: String
}

/// What a successful charge gives back. ≈ Android's `data class PaymentReceipt`.
struct PaymentReceipt: Sendable, Equatable {
    let transactionId: String
    let amountInCents: Int64
    let cardLast4: String
    /// Reward credits earned. Decided by the server, never calculated on the phone.
    let creditsEarned: Int
}

/// Everything that can go wrong while talking to the payment server.
///
/// Conforms to **`Error`** (≈ extending `Exception`) so it can be the failure side of
/// **`Result<Success, PaymentError>`**, which replaces Android's `Outcome<T>`:
/// `.success(value)` ≈ `Outcome.Success(value)`, `.failure(error)` ≈ `Outcome.Failure(error)`.
enum PaymentError: Error, Sendable, Equatable {
    /// The bank said no. Final: retrying the same card won't help.
    case cardDeclined

    /// No definite answer: no connection, a timeout, or a temporary server error (5xx, 408, 429).
    /// The charge MAY have gone through, so a retry must reuse the same idempotency key.
    case networkUnavailable

    /// The payment intent expired, was already paid, or doesn't exist. The store must start a new payment.
    case paymentUnavailable

    case unknown
}

/// A payment intent as the checkout screen needs it. The amount comes from the server, never the app.
struct PaymentIntentDetails: Sendable, Equatable {
    let orderId: String
    let amountInCents: Int64
    let currencyCode: String
}
