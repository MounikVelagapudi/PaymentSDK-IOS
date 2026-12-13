import Testing
@testable import PaymentSDK

/// The repository against the in-memory fake server. Mirrors Android's `PaymentRepositorySandboxTest`.
struct PaymentRepositorySandboxTests {

    private let repository = PaymentRepositoryImpl(api: FakePaymentAPI(latency: .zero))

    /// `async throws` test ≈ `= runTest { }`: it can `await` and fail by throwing.
    private func tokenize(_ number: String) async throws -> CardToken {
        try await repository.tokenizeCard(TestCards.card(number: number)).get() // `.get()` throws on `.failure`
    }

    @Test("approved charge returns a receipt with only the last 4 digits")
    func approvedCharge() async throws {
        let token = try await tokenize(TestCards.visa)

        let receipt = try await repository.charge(token: token, amountInCents: 2500, currencyCode: "USD", idempotencyKey: "key-1").get()

        #expect(receipt.cardLast4 == "4242")
        #expect(receipt.amountInCents == 2500)
        #expect(receipt.transactionId.hasPrefix("txn_"))
        #expect(receipt.creditsEarned == 25) // sandbox rule: 1 credit per whole dollar
    }

    @Test("declined card maps to cardDeclined")
    func declined() async throws {
        let token = try await tokenize(FakePaymentAPI.declinedCard)

        let result = await repository.charge(token: token, amountInCents: 2500, currencyCode: "USD", idempotencyKey: "key-1")

        #expect(result == .failure(.cardDeclined))
    }

    @Test("retrying a lost response with the same key does not charge twice")
    func lostResponseRetry() async throws {
        let token = try await tokenize(FakePaymentAPI.lostResponseCard)

        let firstTry = await repository.charge(token: token, amountInCents: 2500, currencyCode: "USD", idempotencyKey: "key-1")
        let retry = try await repository.charge(token: token, amountInCents: 2500, currencyCode: "USD", idempotencyKey: "key-1").get()
        let retryAgain = try await repository.charge(token: token, amountInCents: 2500, currencyCode: "USD", idempotencyKey: "key-1").get()

        #expect(firstTry == .failure(.networkUnavailable))
        // Same transaction id = the server recognised the retry as the same payment.
        #expect(retry == retryAgain)
    }
}
