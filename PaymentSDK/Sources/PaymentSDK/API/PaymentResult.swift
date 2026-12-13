/// What checkout returns to the host app. Exactly one of these always comes back.
/// ≈ Android's `sealed interface PaymentResult`: a public **`enum` with associated values**, so apps get an
/// exhaustive `switch` (≈ `when`) over `.success`, `.processing`, `.cancelled` and `.failed`.
///
/// Card declines and network errors are NOT returned here: the checkout screen shows them and lets
/// the customer retry. The host app only hears about the final outcome.
public enum PaymentResult: Sendable, Hashable {

    /// The customer was charged.
    case success(Success)

    /// Added in 1.6.0. We DON'T KNOW yet whether the customer was charged. ≈ Android's `PaymentResult.Processing`.
    ///
    /// When it happens: the connection dropped after the card was sent, or the bank is still deciding.
    /// What the app must do: show "Payment processing", do NOT offer to pay again (that could charge twice), and ask
    /// its OWN backend for the order's status. The backend knows the truth from the signed webhook.
    ///
    /// Versioning note (interview point, same as Android): adding a case to a public enum breaks every app with a
    /// `switch` over all the cases. Their code stops compiling until they add `case .processing`. Nothing breaks at
    /// runtime, but it's a SOURCE-breaking change, so think about 2.0.0 vs 1.6.0 before releasing.
    /// (Apple's own frameworks avoid this with **`@unknown default`**: apps must write it for Apple's enums, so Apple
    /// can add cases. That only applies to libraries built with "library evolution" on, not to a source package like this.)
    case processing(Processing)

    /// The customer closed checkout without paying.
    case cancelled

    /// Checkout couldn't run at all, usually an integration mistake.
    case failed(Failed)

    /// The details of a successful payment. Only the last 4 digits of the card ever leave the SDK.
    ///
    /// A `struct` inside the case (not loose associated values), so new fields can be added later
    /// without breaking host apps that `switch` over the result.
    public struct Success: Sendable, Hashable {
        public let transactionId: String
        public let amountInCents: Int64
        public let cardLast4: String
        /// Reward credits the customer earned for this purchase (0 if none).
        public let creditsEarned: Int
        /// The ``PaymentRequest/orderId`` this payment was for, so the app can match it to its own order.
        public let orderId: String

        /// Public so apps can build one in their own tests and previews ≈ Android's public constructor.
        public init(
            transactionId: String,
            amountInCents: Int64,
            cardLast4: String,
            creditsEarned: Int = 0,
            orderId: String = ""
        ) {
            self.transactionId = transactionId
            self.amountInCents = amountInCents
            self.cardLast4 = cardLast4
            self.creditsEarned = creditsEarned
            self.orderId = orderId
        }
    }

    /// Details of a payment whose outcome isn't known yet.
    /// A `struct` (not a loose `orderId: String`) for the same reason as `Success`: fields can be added later.
    public struct Processing: Sendable, Hashable {
        /// The ``PaymentRequest/orderId`` this payment was for, so the app asks its backend about the right order.
        public let orderId: String

        public init(orderId: String) {
            self.orderId = orderId
        }
    }

    /// Why checkout couldn't run.
    public struct Failed: Sendable, Hashable {
        public let reason: FailureReason
        public let message: String

        public init(reason: FailureReason, message: String) {
            self.reason = reason
            self.message = message
        }
    }
}

/// Why checkout couldn't run ≈ Android's `enum class FailureReason`.
public enum FailureReason: Sendable, Hashable {
    /// ``PaymentSDK/initialize(config:)`` wasn't called before starting checkout.
    case notInitialized
    /// The ``PaymentRequest`` couldn't be read. Kept to match Android; a Swift `PaymentRequest` is
    /// already checked when it's created, so today the iOS SDK doesn't return this.
    case invalidRequest
}
