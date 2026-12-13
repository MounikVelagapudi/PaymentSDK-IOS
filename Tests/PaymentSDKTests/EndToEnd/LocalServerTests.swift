import Foundation
import Testing
@testable import PaymentSDK

/// End to end against the REAL shared server (`cd ~/AndroidStudioProjects/PaymentSDK && ./gradlew :server:run`).
/// Off by default, so `swift test` never needs the server. Turn it on with:
///
///     PAYMENTSDK_LOCAL_SERVER=1 swift test --filter LocalServerTests
///     TEST_RUNNER_PAYMENTSDK_LOCAL_SERVER=1 xcodebuild test -scheme PaymentSDK -destination '...'   (Simulator)
///
/// **`.enabled(if:)`** is a test **trait** that skips the suite unless the condition is true ≈ JUnit's `Assume`.
/// **`.serialized`** runs these tests one at a time (they share one server) ≈ no parallel execution.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["PAYMENTSDK_LOCAL_SERVER"] != nil), .serialized)
struct LocalServerTests {

    /// The iOS Simulator shares the Mac's network, so `localhost` is the Mac (the Android emulator needs `10.0.2.2`).
    private let baseURL = URL(string: "http://localhost:8080/")!
    private let payWithCard: PayWithCardUseCase

    init() {
        // The server needs the publishable key on /v1/tokens and /v1/charges (401 without it), exactly like a real app.
        let api = URLSessionPaymentAPI(baseURL: baseURL, publishableKey: PaymentSDKSandbox.publishableKey)
        payWithCard = PayWithCardUseCase(repository: PaymentRepositoryImpl(api: api))
    }

    private func pay(_ number: String, key: String) async -> Result<PaymentReceipt, PaymentError> {
        await payWithCard(card: TestCards.card(number: number), amountInCents: 2500, currencyCode: "USD", idempotencyKey: key)
    }

    @Test("approved card is charged and earns credits from the server")
    func approved() async throws {
        let receipt = try await pay(TestCards.visa, key: UUID().uuidString).get()

        #expect(receipt.cardLast4 == "4242")
        #expect(receipt.creditsEarned == 25) // the server's RewardsPolicy: 1 credit per whole dollar
    }

    @Test("declined card is declined")
    func declined() async {
        #expect(await pay("4000000000000002", key: UUID().uuidString) == .failure(.cardDeclined))
    }

    @Test("without the publishable key the server refuses to take card numbers")
    func noKeyIsRefused() async {
        let keyless = PayWithCardUseCase(repository: PaymentRepositoryImpl(api: URLSessionPaymentAPI(baseURL: baseURL)))

        let result = await keyless(card: TestCards.card(), amountInCents: 2500, currencyCode: "USD", idempotencyKey: UUID().uuidString)

        // The server answers 401. That's a setup mistake, not a network problem, so the SDK reports `.unknown`
        // (final) and NOT `.networkUnavailable` (which would mean "maybe charged, retry with the same key").
        #expect(result == .failure(.unknown))
    }

    @Test("lost first response: the retry with the same key succeeds and the server records ONE payment")
    func lostResponse() async throws {
        let key = UUID().uuidString

        let firstTry = await pay("4000000000000119", key: key)
        #expect(firstTry == .failure(.networkUnavailable))

        let receipt = try await pay("4000000000000119", key: key).get()

        // Ask the server's ledger how many payments carry this transaction id.
        let (data, _) = try await URLSession.shared.data(from: baseURL.appending(path: "v1/payments"))
        let payments = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] ?? []
        #expect(payments.filter { $0["transactionId"] as? String == receipt.transactionId }.count == 1)
    }
}
