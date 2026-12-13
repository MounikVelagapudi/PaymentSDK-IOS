// DTOs = the exact shape of the server's JSON. They stay in the data layer;
// the rest of the SDK only sees domain models (see PaymentMappers.swift).
//
// Server contract (identical to Android):
//   POST /v1/tokens   {cardNumber, expiryMonth, expiryYear, cvv}   -> 200 {token, last4}
//   POST /v1/charges  {token, amountInCents, currency}
//                     header Idempotency-Key: <uuid>
//                     -> 200 {status, transactionId?, creditsEarned?}
//   status is "APPROVED" or "DECLINED". A decline is a normal answer, not an HTTP error.
//
// **`Codable`** ≈ kotlinx.serialization's `@Serializable`: the compiler writes the JSON encoding/decoding.
// Property names = JSON keys. Unknown JSON keys are ignored by default (≈ `ignoreUnknownKeys = true`).
// `Encodable` = can only be written to JSON, `Decodable` = can only be read from JSON.

struct TokenizeRequestDTO: Encodable, Sendable {
    let cardNumber: String
    let expiryMonth: Int
    let expiryYear: Int
    let cvv: String
}

/// Masked so the request can't leak card data into logs. ≈ Android's overridden `toString()`.
extension TokenizeRequestDTO: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    var description: String { "TokenizeRequestDTO(cardNumber=•••• \(cardNumber.suffix(4)))" }
    var debugDescription: String { description }
    var customMirror: Mirror { Mirror(self, children: ["cardNumber": "•••• \(cardNumber.suffix(4))", "cvv": "•••"]) }
}

struct TokenizeResponseDTO: Codable, Sendable, Equatable {
    let token: String
    let last4: String
}

struct ChargeRequestDTO: Codable, Sendable, Equatable {
    let token: String
    let amountInCents: Int64
    let currency: String
}

struct ChargeResponseDTO: Codable, Sendable, Equatable {
    /// "APPROVED" or "DECLINED".
    let status: String
    /// Only present when approved. Optional (`String?`) ≈ Kotlin `String? = null`: a missing key decodes as `nil`.
    let transactionId: String?
    /// Reward credits the customer earned for this purchase. Added in 1.2.0 (Android).
    /// Defaults to 0, so responses from servers that don't send it still parse.
    let creditsEarned: Int

    init(status: String, transactionId: String?, creditsEarned: Int = 0) {
        self.status = status
        self.transactionId = transactionId
        self.creditsEarned = creditsEarned
    }

    /// **`CodingKeys`** lists the JSON keys. Swift writes it for you, but we need it to customise decoding below.
    private enum CodingKeys: String, CodingKey {
        case status, transactionId, creditsEarned
    }

    /// Custom decoding, only to give `creditsEarned` a default. Kotlin's `val creditsEarned: Int = 0` does this
    /// automatically; Swift's generated `Codable` would fail on a missing non-optional key instead.
    /// **`decodeIfPresent`** returns `nil` for a missing key, and `?? 0` turns that into 0.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        status = try container.decode(String.self, forKey: .status)
        transactionId = try container.decodeIfPresent(String.self, forKey: .transactionId)
        creditsEarned = try container.decodeIfPresent(Int.self, forKey: .creditsEarned) ?? 0
    }
}

// Payment intents (1.5.0). The merchant's backend creates them with its secret key; the SDK only
// reads and pays them, authenticated with the publishable key (Authorization: Bearer pk_...).
//   POST /v1/payment_intents/retrieve {clientSecret}         -> 200 PaymentIntentDTO | 404 | 410 expired
//   POST /v1/payment_intents/confirm  {clientSecret, token}  -> 200 ChargeResponseDTO | 404 | 409 paid | 410
//                                     header Idempotency-Key: <uuid>

struct RetrievePaymentIntentRequestDTO: Codable, Sendable, Equatable {
    let clientSecret: String
}

struct PaymentIntentDTO: Codable, Sendable, Equatable {
    let id: String
    let orderId: String
    let amountInCents: Int64
    let currency: String
    /// "REQUIRES_PAYMENT" or "SUCCEEDED".
    let status: String
}

struct ConfirmPaymentIntentRequestDTO: Codable, Sendable, Equatable {
    let clientSecret: String
    let token: String
}
