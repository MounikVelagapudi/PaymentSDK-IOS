// Converts between DTOs (server JSON) and domain models.
// `extension CardDetails { func ... }` ≈ Kotlin extension functions like `fun CardDetails.toTokenizeRequest()`.

extension CardDetails {
    func toTokenizeRequest() -> TokenizeRequestDTO {
        TokenizeRequestDTO(cardNumber: number, expiryMonth: expiryMonth, expiryYear: expiryYear, cvv: cvv)
    }
}

extension TokenizeResponseDTO {
    func toDomain() -> CardToken {
        CardToken(value: token, last4: last4)
    }
}
