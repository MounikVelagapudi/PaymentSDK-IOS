import Foundation

/// Talks to `PaymentAPI` and turns DTOs and thrown errors into domain `Result`s.
/// `struct ...: PaymentRepository` ≈ `class PaymentRepositoryImpl(...) : PaymentRepository`.
struct PaymentRepositoryImpl: PaymentRepository {
    let api: any PaymentAPI
    /// Added in 2.1.0. A `var` with a default, so `PaymentRepositoryImpl(api:)` still works (tests use it).
    var log: SdkLog = .none

    func tokenizeCard(_ card: CardDetails) async -> Result<CardToken, PaymentError> {
        await safeCall("tokenize") {
            .success(try await api.tokenize(card.toTokenizeRequest()).toDomain())
        }
    }

    func charge(
        token: CardToken,
        amountInCents: Int64,
        currencyCode: String,
        idempotencyKey: String
    ) async -> Result<PaymentReceipt, PaymentError> {
        await safeCall("charge") {
            let response = try await api.charge(
                ChargeRequestDTO(token: token.value, amountInCents: amountInCents, currency: currencyCode),
                idempotencyKey: idempotencyKey
            )
            return response.toReceipt(token: token, amountInCents: amountInCents, log: log)
        }
    }

    func retrievePaymentIntent(clientSecret: String) async -> Result<PaymentIntentDetails, PaymentError> {
        await safeCall("retrieve payment intent", intentCall: true) {
            let intent = try await api.retrievePaymentIntent(RetrievePaymentIntentRequestDTO(clientSecret: clientSecret))
            if intent.status == "SUCCEEDED" { return .failure(.paymentUnavailable) }
            return .success(PaymentIntentDetails(orderId: intent.orderId, amountInCents: intent.amountInCents, currencyCode: intent.currency))
        }
    }

    func confirmPaymentIntent(
        clientSecret: String,
        token: CardToken,
        amountInCents: Int64,
        idempotencyKey: String
    ) async -> Result<PaymentReceipt, PaymentError> {
        await safeCall("confirm payment intent", intentCall: true) {
            try await api.confirmPaymentIntent(
                ConfirmPaymentIntentRequestDTO(clientSecret: clientSecret, token: token.value),
                idempotencyKey: idempotencyKey
            ).toReceipt(token: token, amountInCents: amountInCents, log: log)
        }
    }

    /// One place that turns thrown errors into `PaymentError`, so nothing above the data layer ever has to catch.
    /// Generic `<T>` ≈ Kotlin's `<T>`. `do { try ... } catch` ≈ `try { ... } catch`.
    private func safeCall<T>(
        _ operation: String,
        intentCall: Bool = false,
        _ block: () async throws -> Result<T, PaymentError>
    ) async -> Result<T, PaymentError> {
        do {
            return try await block()
        } catch is CancellationError {
            // The task was cancelled mid-request (≈ CancellationException). We can't know if the server charged,
            // so it's treated like a network error: a retry keeps the same idempotency key.
            return .failure(.networkUnavailable)
        } catch let error as URLError {
            // ≈ IOException: no connection, or a timeout. We don't know if the server got the request.
            log.error("\(operation) failed: network error (URLError \(error.code.rawValue))")
            return .failure(.networkUnavailable)
        } catch PaymentAPIError.httpStatus(let code) {
            // ≈ `catch (e: HttpException)`. Pattern-matching a `catch` on an enum case pulls out its value.
            // Only the status code: the response body could echo back request data.
            log.error("\(operation) failed: HTTP \(code)")
            return .failure(Self.paymentError(forHTTPStatus: code, intentCall: intentCall))
        } catch {
            // e.g. DecodingError: the server sent JSON we don't understand.
            log.error("\(operation) failed: unexpected response", error)
            return .failure(.unknown)
        }
    }

    /// Which HTTP errors are "maybe it worked, retry with the same key" and which are final.
    /// 408 timeout, 429 too many requests and 5xx server errors: the outcome is unknown, retry is safe.
    /// Anything else (400, 401, 404, 422...) is a bug or a config problem; retrying won't help.
    static func paymentError(forHTTPStatus code: Int, intentCall: Bool = false) -> PaymentError {
        if code == 408 || code == 429 || code >= 500 { return .networkUnavailable }
        // On intent endpoints these describe the intent: 404 unknown, 409 already paid, 410 expired.
        if intentCall && [404, 409, 410].contains(code) { return .paymentUnavailable }
        return .unknown
    }
}

extension ChargeResponseDTO {
    /// Shared by `charge` and `confirmPaymentIntent`: both answer with the same charge response.
    func toReceipt(token: CardToken, amountInCents: Int64, log: SdkLog = .none) -> Result<PaymentReceipt, PaymentError> {
        // `switch` with `where` conditions ≈ Kotlin's `when { condition -> ... }`.
        switch status {
        case "APPROVED" where transactionId != nil:
            .success(PaymentReceipt(
                transactionId: transactionId!,
                amountInCents: amountInCents,
                cardLast4: token.last4,
                // A buggy server must never take credits away: clamp to 0 ≈ `coerceAtLeast(0)`.
                creditsEarned: max(creditsEarned, 0)
            ))
        case "DECLINED":
            .failure(.cardDeclined)
        default:
            unexpected(log)
        }
    }

    private func unexpected(_ log: SdkLog) -> Result<PaymentReceipt, PaymentError> {
        log.error("Unexpected payment status from server: \(status)")
        return .failure(.unknown)
    }
}
