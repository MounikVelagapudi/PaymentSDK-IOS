import Foundation

/// An in-memory payment server for the sandbox. Behaves like a real one:
/// - card numbers go in, tokens come out
/// - charges are idempotent: the same key always returns the first result
/// - approved charges earn reward credits (1 per whole dollar)
/// - special test cards trigger declines and lost responses
/// - payment intents need the sandbox publishable key, expire, and can be paid only once
///
/// **`actor`** ≈ a Kotlin class whose every method runs under one `Mutex`: only one caller at a time can touch
/// its properties, so plain `Set`/`Dictionary` are safe here (Android needs `ConcurrentHashMap` for this).
/// Calling an actor's method from outside needs `await`, because the caller may have to wait its turn.
actor FakePaymentAPI: PaymentAPI {

    /// Always declined by the "bank".
    static let declinedCard = "4000000000000002"

    /// Charged, but the first response is lost. Retrying with the same key must NOT charge again.
    static let lostResponseCard = "4000000000000119"

    private let latency: Duration
    private let publishableKey: String?
    private let intents: SandboxIntentStore
    private var decliningTokens: Set<String> = []
    private var tokensThatLoseFirstResponse: Set<String> = []
    private var chargesByIdempotencyKey: [String: ChargeResponseDTO] = [:] // `[K: V]` ≈ `MutableMap<K, V>`
    private var lastFourByToken: [String: String] = [:]

    /// **`Duration`** ≈ `kotlin.time.Duration`; `.milliseconds(800)` ≈ `800.milliseconds`.
    init(latency: Duration = .milliseconds(800), publishableKey: String? = nil, intents: SandboxIntentStore = .shared) {
        self.latency = latency
        self.publishableKey = publishableKey
        self.intents = intents
    }

    func tokenize(_ request: TokenizeRequestDTO) async throws -> TokenizeResponseDTO {
        try await Task.sleep(for: latency) // ≈ `delay(latencyMillis)`; doesn't block a thread
        let token = "tok_" + UUID().uuidString.prefix(12).lowercased()
        lastFourByToken[token] = String(request.cardNumber.suffix(4))
        switch request.cardNumber {
        case Self.declinedCard: decliningTokens.insert(token) // `Self` = this type ≈ referring to the companion
        case Self.lostResponseCard: tokensThatLoseFirstResponse.insert(token)
        default: break
        }
        return TokenizeResponseDTO(token: token, last4: String(request.cardNumber.suffix(4)))
    }

    func charge(_ request: ChargeRequestDTO, idempotencyKey: String) async throws -> ChargeResponseDTO {
        try await Task.sleep(for: latency)
        // Seen this key before? Return the stored answer and never charge again.
        if let stored = chargesByIdempotencyKey[idempotencyKey] {
            return stored
        }
        let response = decliningTokens.contains(request.token)
            ? ChargeResponseDTO(status: "DECLINED", transactionId: nil)
            : ChargeResponseDTO(
                status: "APPROVED",
                transactionId: "txn_" + UUID().uuidString.prefix(12).lowercased(),
                // Sandbox rewards rule: 1 credit per whole dollar spent ($25.00 -> 25 credits).
                creditsEarned: Int(request.amountInCents / 100)
            )
        chargesByIdempotencyKey[idempotencyKey] = response

        // Simulates the worst case: the server charged the card, but the response never reached the phone.
        // A retry with the same key isn't a new charge, so it gets the stored response back.
        // `URLError(.networkConnectionLost)` ≈ throwing an `IOException`.
        if tokensThatLoseFirstResponse.contains(request.token) {
            throw URLError(.networkConnectionLost)
        }
        return response
    }

    func retrievePaymentIntent(_ request: RetrievePaymentIntentRequestDTO) async throws -> PaymentIntentDTO {
        try await Task.sleep(for: latency)
        try requirePublishableKey()
        guard let intent = intents.byClientSecret(request.clientSecret) else { throw PaymentAPIError.httpStatus(404) }
        if !intent.succeeded && intents.isExpired(intent) { throw PaymentAPIError.httpStatus(410) }
        return PaymentIntentDTO(
            id: intent.id,
            orderId: intent.orderId,
            amountInCents: intent.amountInCents,
            currency: intent.currency,
            status: intent.succeeded ? "SUCCEEDED" : "REQUIRES_PAYMENT"
        )
    }

    func confirmPaymentIntent(_ request: ConfirmPaymentIntentRequestDTO, idempotencyKey: String) async throws -> ChargeResponseDTO {
        try requirePublishableKey()
        guard let intent = intents.byClientSecret(request.clientSecret) else { throw PaymentAPIError.httpStatus(404) }
        let scopedKey = "\(intent.id):\(idempotencyKey)"
        // A retry of a request that already went through gets its original answer, even if the intent is now paid.
        if chargesByIdempotencyKey[scopedKey] == nil {
            if intent.succeeded { throw PaymentAPIError.httpStatus(409) }
            if intents.isExpired(intent) { throw PaymentAPIError.httpStatus(410) }
        }
        let response = try await charge(
            ChargeRequestDTO(token: request.token, amountInCents: intent.amountInCents, currency: intent.currency),
            idempotencyKey: scopedKey
        )
        if response.status == "APPROVED", let transactionId = response.transactionId {
            intents.markSucceeded(id: intent.id, transactionId: transactionId, cardLast4: lastFourByToken[request.token] ?? "")
        }
        return response
    }

    private func requirePublishableKey() throws {
        if publishableKey != PaymentSDKSandbox.publishableKey { throw PaymentAPIError.httpStatus(401) }
    }
}
