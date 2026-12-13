/// The payment flow: tokenize the card, then charge the token.
struct PayWithCardUseCase: Sendable {
    let repository: any PaymentRepository // `any PaymentRepository` = "some object implementing the protocol"

    /// **`callAsFunction`** lets callers write `payWithCard(...)` ≈ Kotlin's `operator fun invoke`.
    func callAsFunction(
        card: CardDetails,
        amountInCents: Int64,
        currencyCode: String,
        idempotencyKey: String
    ) async -> Result<PaymentReceipt, PaymentError> {
        // `await` marks the point where the function may pause ≈ calling a suspend fun.
        switch await repository.tokenizeCard(card) {
        case .failure(let error):
            return .failure(error)
        case .success(let token):
            return await repository.charge(
                token: token,
                amountInCents: amountInCents,
                currencyCode: currencyCode,
                idempotencyKey: idempotencyKey
            )
        }
    }
}
