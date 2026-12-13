import Foundation
import Testing
@testable import PaymentSDK

/// Checks what PaymentSDK SENDS: the right method, path, JSON and headers. Mirrors Android's `PaymentApiTest`.
struct PaymentAPITests {

    private let server = StubServer()
    private let api: URLSessionPaymentAPI

    init() {
        api = URLSessionPaymentAPI(baseURL: server.baseURL, session: server.makeSession())
    }

    @Test("tokenize posts the card as JSON to v1/tokens")
    func tokenizePostsJSON() async throws {
        server.enqueue(.http(status: 200, body: #"{"token":"tok_1","last4":"4242"}"#)) // `#"..."#` = raw string, no escaping

        let response = try await api.tokenize(TokenizeRequestDTO(cardNumber: TestCards.visa, expiryMonth: 12, expiryYear: 2030, cvv: "123"))

        // `try #require(x)` ≈ `assertNotNull(x)` that also unwraps it; the test stops here if it's nil.
        let request = try #require(server.takeRequest())
        #expect(request.method == "POST")
        #expect(request.path == "/api/v1/tokens")
        #expect(request.headers["Content-Type"]?.hasPrefix("application/json") == true)
        #expect(request.jsonBody["cardNumber"] as? String == TestCards.visa)
        #expect(request.jsonBody["expiryMonth"] as? Int == 12)
        #expect(request.jsonBody["expiryYear"] as? Int == 2030)
        #expect(response.token == "tok_1")
    }

    @Test("charge sends the idempotency key header")
    func chargeSendsIdempotencyKey() async throws {
        server.enqueue(.http(status: 200, body: #"{"status":"APPROVED","transactionId":"txn_1"}"#))

        _ = try await api.charge(ChargeRequestDTO(token: "tok_1", amountInCents: 2500, currency: "USD"), idempotencyKey: "key-123")

        let request = try #require(server.takeRequest())
        #expect(request.path == "/api/v1/charges")
        #expect(request.headers["Idempotency-Key"] == "key-123")
        #expect(request.jsonBody["amountInCents"] as? Int == 2500)
        #expect(request.jsonBody["currency"] as? String == "USD")
        #expect(request.jsonBody["token"] as? String == "tok_1")
    }

    @Test("every request carries the SDK version headers")
    func versionHeaders() async throws {
        server.enqueue(.http(status: 200, body: #"{"token":"tok_1","last4":"4242"}"#))

        _ = try await api.tokenize(TokenizeRequestDTO(cardNumber: TestCards.visa, expiryMonth: 12, expiryYear: 2030, cvv: "123"))

        let request = try #require(server.takeRequest())
        #expect(request.headers["User-Agent"] == "PaymentSDK-iOS/\(PaymentSDK.version)")
        #expect(request.headers["X-PaymentSDK-Version"] == PaymentSDK.version)
    }

    @Test("a base URL with a trailing slash works too")
    func trailingSlash() async throws {
        let api = URLSessionPaymentAPI(baseURL: URL(string: "https://\(server.host)/api/")!, session: server.makeSession())
        server.enqueue(.http(status: 200, body: #"{"token":"tok_1","last4":"4242"}"#))

        _ = try await api.tokenize(TokenizeRequestDTO(cardNumber: TestCards.visa, expiryMonth: 12, expiryYear: 2030, cvv: "123"))

        #expect(server.takeRequest()?.path == "/api/v1/tokens")
    }

    @Test("unknown fields in the response are ignored so old SDK versions keep working")
    func unknownFieldsIgnored() async throws {
        server.enqueue(.http(status: 200, body: #"{"token":"tok_1","last4":"4242","brand":"visa","addedIn":"server v2"}"#))

        let response = try await api.tokenize(TokenizeRequestDTO(cardNumber: TestCards.visa, expiryMonth: 12, expiryYear: 2030, cvv: "123"))

        #expect(response.token == "tok_1")
    }

    @Test("a non-2xx answer throws its status code")
    func httpErrorThrows() async {
        server.enqueue(.http(status: 503))

        // `#expect(throws:)` ≈ `assertThrows`: passes only if the code throws exactly this error.
        await #expect(throws: PaymentAPIError.httpStatus(503)) {
            try await api.charge(ChargeRequestDTO(token: "t", amountInCents: 1, currency: "USD"), idempotencyKey: "k")
        }
    }
}
