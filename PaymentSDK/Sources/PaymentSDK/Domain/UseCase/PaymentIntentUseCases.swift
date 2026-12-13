/// Reads what a payment intent asks for, so checkout can show the server's amount.
/// Also behind the headless `PaymentSDK.retrievePaymentIntent`: one core, two front doors.
struct LoadPaymentIntentUseCase: Sendable {
    let repository: any PaymentRepository

    func callAsFunction(clientSecret: String) async -> Result<PaymentIntentDetails, PaymentError> {
        await repository.retrievePaymentIntent(clientSecret: clientSecret)
    }
}

/// The payment-intent flow: tokenize the card, then confirm the intent with that token.
struct PayPaymentIntentUseCase: Sendable {
    let repository: any PaymentRepository

    func callAsFunction(
        card: CardDetails,
        clientSecret: String,
        amountInCents: Int64,
        idempotencyKey: String
    ) async -> Result<PaymentReceipt, PaymentError> {
        switch await repository.tokenizeCard(card) {
        case .failure(let error):
            return .failure(error)
        case .success(let token):
            return await repository.confirmPaymentIntent(
                clientSecret: clientSecret,
                token: token,
                amountInCents: amountInCents,
                idempotencyKey: idempotencyKey
            )
        }
    }
}
