import Foundation

/// Thrown when the server answers with a non-2xx HTTP status ≈ Retrofit's `HttpException`.
enum PaymentAPIError: Error, Equatable {
    case httpStatus(Int)
}

/// The real `PaymentAPI`, built on **`URLSession`** (Apple's built-in HTTP client ≈ OkHttp).
/// ≈ what Retrofit generates from Android's `PaymentApi` interface + `PaymentApiFactory` + the headers interceptor.
struct URLSessionPaymentAPI: PaymentAPI {

    private let baseURL: URL
    private let session: URLSession
    /// Sent as `Authorization: Bearer pk_...`. Only a publishable key ever gets here (`PaymentSDKConfig` checks).
    private let publishableKey: String?

    /// `session` is injectable so tests can pass one with a fake network (`StubURLProtocol`) ≈ passing a test
    /// `OkHttpClient` to `PaymentApiFactory.create`.
    init(baseURL: URL, publishableKey: String? = nil, session: URLSession = URLSessionPaymentAPI.makeSession()) {
        self.baseURL = baseURL
        self.publishableKey = publishableKey
        self.session = session
    }

    /// Builds the production `URLSession` ≈ `defaultOkHttpClient()`.
    ///
    /// - **`.ephemeral`** configuration: nothing is cached or written to disk (no HTTP cache, no cookies),
    ///   because these requests carry card data.
    /// - `timeoutIntervalForRequest` ≈ OkHttp's `readTimeout`: give up if no data arrives for 30 s
    ///   (card networks can be slow). `timeoutIntervalForResource` caps the whole request at 60 s.
    /// - Deliberately **no request logging**: the tokenize body contains the card number (PCI).
    static func makeSession(configuration: URLSessionConfiguration = .ephemeral) -> URLSession {
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }

    func tokenize(_ request: TokenizeRequestDTO) async throws -> TokenizeResponseDTO {
        try await post("v1/tokens", body: request)
    }

    func charge(_ request: ChargeRequestDTO, idempotencyKey: String) async throws -> ChargeResponseDTO {
        try await post("v1/charges", body: request, headers: ["Idempotency-Key": idempotencyKey])
    }

    func retrievePaymentIntent(_ request: RetrievePaymentIntentRequestDTO) async throws -> PaymentIntentDTO {
        try await post("v1/payment_intents/retrieve", body: request)
    }

    func confirmPaymentIntent(_ request: ConfirmPaymentIntentRequestDTO, idempotencyKey: String) async throws -> ChargeResponseDTO {
        try await post("v1/payment_intents/confirm", body: request, headers: ["Idempotency-Key": idempotencyKey])
    }

    /// One POST with a JSON body, decoded into `Response`.
    /// `<Body: Encodable, Response: Decodable>` = generic types with constraints ≈ `<B : Any, R : Any>` with bounds.
    private func post<Body: Encodable, Response: Decodable>(
        _ path: String,
        body: Body,
        headers: [String: String] = [:]
    ) async throws -> Response {
        // `appending(path:)` adds "/" when needed, so a base URL with or without a trailing slash both work
        // (Retrofit needs the slash; partners shouldn't have to know).
        var request = URLRequest(url: baseURL.appending(path: path)) // ≈ OkHttp `Request.Builder().url(...)`
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(body) // ≈ the kotlinx.serialization converter
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // So the backend knows which SDK version is calling ≈ `PaymentSDKHeadersInterceptor`.
        request.setValue("PaymentSDK-iOS/\(PaymentSDK.version)", forHTTPHeaderField: "User-Agent")
        request.setValue(PaymentSDK.version, forHTTPHeaderField: "X-PaymentSDK-Version")
        if let publishableKey {
            request.setValue("Bearer \(publishableKey)", forHTTPHeaderField: "Authorization")
        }
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }

        // `session.data(for:)` is the async version of a network call ≈ a Retrofit `suspend fun`.
        // It throws `URLError` for no connection / timeout / dropped connection (≈ `IOException`).
        let (data, response) = try await session.data(for: request)

        // `as?` = a safe cast that gives `nil` if it fails ≈ Kotlin's `as?`.
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200..<300).contains(http.statusCode) else { throw PaymentAPIError.httpStatus(http.statusCode) }

        // Throws `DecodingError` for JSON we don't understand ≈ `SerializationException`.
        return try JSONDecoder().decode(Response.self, from: data)
    }
}
