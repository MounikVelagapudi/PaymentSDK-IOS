import Foundation
import Testing
@testable import PaymentSDK

/// Checks how PaymentSDK REACTS to every kind of server answer: success, decline, HTTP errors,
/// broken JSON, dropped connections and timeouts. Mirrors Android's `PaymentRepositoryRemoteTest`.
struct PaymentRepositoryRemoteTests {

    private let server = StubServer()
    private let repository: PaymentRepositoryImpl
    private let token = CardToken(value: "tok_1", last4: "4242")

    init() {
        repository = PaymentRepositoryImpl(api: URLSessionPaymentAPI(baseURL: server.baseURL, session: server.makeSession()))
    }

    private func respond(_ status: Int, _ body: String = "") {
        server.enqueue(.http(status: status, body: body))
    }

    private func charge() async -> Result<PaymentReceipt, PaymentError> {
        await repository.charge(token: token, amountInCents: 2500, currencyCode: "USD", idempotencyKey: "key-1")
    }

    @Test("tokenize maps the response to a CardToken")
    func tokenize() async {
        respond(200, #"{"token":"tok_abc","last4":"4242"}"#)

        #expect(await repository.tokenizeCard(TestCards.card()) == .success(CardToken(value: "tok_abc", last4: "4242")))
    }

    @Test("approved charge becomes a receipt with the credits the server awarded")
    func approved() async {
        respond(200, #"{"status":"APPROVED","transactionId":"txn_1","creditsEarned":50}"#)

        #expect(await charge() == .success(PaymentReceipt(transactionId: "txn_1", amountInCents: 2500, cardLast4: "4242", creditsEarned: 50)))
    }

    @Test("server that does not send credits yet means 0 credits")
    func missingCredits() async throws {
        respond(200, #"{"status":"APPROVED","transactionId":"txn_1"}"#)

        #expect(try await charge().get().creditsEarned == 0)
    }

    @Test("negative credits from a buggy server are clamped to 0")
    func negativeCredits() async throws {
        respond(200, #"{"status":"APPROVED","transactionId":"txn_1","creditsEarned":-5}"#)

        #expect(try await charge().get().creditsEarned == 0)
    }

    @Test("declined charge becomes cardDeclined")
    func declined() async {
        respond(200, #"{"status":"DECLINED"}"#)

        #expect(await charge() == .failure(.cardDeclined))
    }

    /// **Parameterized test** ≈ JUnit's `@ParameterizedTest`: runs once per value in `arguments`.
    @Test("temporary server errors are retryable", arguments: [500, 502, 503, 408, 429])
    func retryableStatus(status: Int) async {
        respond(status)

        #expect(await charge() == .failure(.networkUnavailable))
    }

    @Test("client errors are not retryable", arguments: [400, 401, 404, 422])
    func finalStatus(status: Int) async {
        respond(status, #"{"error":"invalid_amount"}"#)

        #expect(await charge() == .failure(.unknown))
    }

    @Test("malformed JSON becomes unknown instead of crashing")
    func malformedJSON() async {
        respond(200, #"{"status": "#)

        #expect(await charge() == .failure(.unknown))
    }

    @Test("approved without a transaction id is treated as unknown")
    func approvedWithoutTransactionId() async {
        respond(200, #"{"status":"APPROVED"}"#)

        #expect(await charge() == .failure(.unknown))
    }

    @Test("connection dropped mid-request is retryable")
    func connectionDropped() async {
        server.enqueue(.failure(.networkConnectionLost))

        #expect(await charge() == .failure(.networkUnavailable))
    }

    @Test("slow server times out and is retryable")
    func timeout() async {
        server.enqueue(.failure(.timedOut))

        #expect(await charge() == .failure(.networkUnavailable))
    }

    @Test("no internet connection is retryable")
    func offline() async {
        server.enqueue(.failure(.notConnectedToInternet))

        #expect(await charge() == .failure(.networkUnavailable))
    }
}
