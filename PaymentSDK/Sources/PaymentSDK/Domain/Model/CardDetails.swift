/// A card that passed validation. Only lives in memory for the few seconds until it's tokenized.
/// It is never saved to disk, logged, or put in `UserDefaults` (≈ SharedPreferences).
///
/// `Equatable` ≈ the `equals()` a `data class` generates; tests use it with `==`.
struct CardDetails: Sendable, Equatable {
    let number: String
    let expiryMonth: Int
    /// Full year, e.g. 2028.
    let expiryYear: Int
    let cvv: String

    /// Computed property (no stored value) ≈ Kotlin `val last4: String get() = number.takeLast(4)`.
    var last4: String { String(number.suffix(4)) }
}

/// Masked `description` ≈ Android's overridden `toString()`: the number or CVV can never appear in a log
/// or crash report by accident.
extension CardDetails: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    var description: String { "CardDetails(number=•••• \(last4), expiry=\(expiryMonth)/\(expiryYear), cvv=•••)" }
    var debugDescription: String { description }
    /// `customMirror` controls what `dump(card)` and Xcode's variables view list. Without it they would
    /// show every stored property, including the full number. (No Android equivalent; Kotlin has no `dump`.)
    var customMirror: Mirror { Mirror(self, children: ["number": "•••• \(last4)", "cvv": "•••"]) }
}
