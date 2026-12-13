/// Result of validating what the customer typed.
///
/// Swift `enum` with **associated values** (`case valid(CardDetails)`) ≈ Kotlin `sealed interface` with
/// `data class` subtypes. `switch` over it must handle every case, like `when` on a sealed type.
enum CardValidation: Equatable {
    case valid(CardDetails)
    /// At least one field has an error. Fields without an error are `nil` (≈ `null`).
    case invalid(numberError: CardFieldError?, expiryError: CardFieldError?, cvvError: CardFieldError?)
}

/// What's wrong with one field. Plain enum ≈ Kotlin `enum class CardFieldError`.
enum CardFieldError: Sendable, Equatable {
    case required
    case invalid
    case expired
}
