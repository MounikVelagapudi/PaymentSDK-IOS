/// What the domain layer needs from "the payment server".
/// The domain only knows this protocol; the data layer decides how it's done (fake server, URLSession, ...).
///
/// **`protocol`** ≈ Kotlin `interface`. **`async`** ≈ `suspend`: the function can pause without blocking a thread.
/// `: Sendable` means every implementation must be safe to share between threads.
protocol PaymentRepository: Sendable {

    /// Swaps the raw card for a token.
    func tokenizeCard(_ card: CardDetails) async -> Result<CardToken, PaymentError>

    /// Charges a token. Sending the same `idempotencyKey` twice never charges twice:
    /// the server returns the first result again.
    func charge(
        token: CardToken,
        amountInCents: Int64,
        currencyCode: String,
        idempotencyKey: String
    ) async -> Result<PaymentReceipt, PaymentError>

    /// What a payment intent asks for. Fails with `.paymentUnavailable` for unknown, expired or paid intents.
    func retrievePaymentIntent(clientSecret: String) async -> Result<PaymentIntentDetails, PaymentError>

    /// Pays a payment intent with a token. The server charges the intent's amount; `amountInCents` is only
    /// copied into the receipt. Same idempotency rules as `charge`.
    func confirmPaymentIntent(
        clientSecret: String,
        token: CardToken,
        amountInCents: Int64,
        idempotencyKey: String
    ) async -> Result<PaymentReceipt, PaymentError>
}
