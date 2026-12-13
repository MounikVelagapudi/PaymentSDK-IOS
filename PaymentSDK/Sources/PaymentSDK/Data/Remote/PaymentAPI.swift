/// The payment server's endpoints. ≈ Android's Retrofit `interface PaymentApi`.
///
/// Two implementations:
/// - `URLSessionPaymentAPI` talks to a real server (step 3).
/// - `FakePaymentAPI` is the offline sandbox server, in memory.
///
/// **`throws`** ≈ a Kotlin function that can throw: failures are thrown, not returned.
/// `URLError` (≈ `IOException`: no connection / timeout), `PaymentAPIError.httpStatus` (≈ `HttpException`) and
/// `DecodingError` (≈ `SerializationException`). `PaymentRepositoryImpl` turns them into `PaymentError`s.
protocol PaymentAPI: Sendable {

    /// `POST v1/tokens`
    func tokenize(_ request: TokenizeRequestDTO) async throws -> TokenizeResponseDTO

    /// `POST v1/charges` with the `Idempotency-Key` header.
    func charge(_ request: ChargeRequestDTO, idempotencyKey: String) async throws -> ChargeResponseDTO

    /// `POST v1/payment_intents/retrieve`. POST so the client secret travels in the body, not the URL.
    func retrievePaymentIntent(_ request: RetrievePaymentIntentRequestDTO) async throws -> PaymentIntentDTO

    /// `POST v1/payment_intents/confirm` with the `Idempotency-Key` header.
    func confirmPaymentIntent(_ request: ConfirmPaymentIntentRequestDTO, idempotencyKey: String) async throws -> ChargeResponseDTO
}
