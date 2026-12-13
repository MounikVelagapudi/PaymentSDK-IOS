/// Raw text the customer typed, before validation.
///
/// `struct` ≈ Kotlin `data class` (but copied when passed around). `Sendable` = safe to hand to another
/// thread (all its properties are immutable values), which Swift 6 checks at compile time.
struct CardInput: Sendable {
    let number: String
    let expiryMonth: String
    let expiryYear: String
    let cvv: String
}

/// `extension X: CustomStringConvertible` ≈ overriding `toString()`: controls what `"\(input)"` and
/// `print(input)` show. Masked, so typed card data can never end up in a log. (Android doesn't mask
/// `CardInput`; the iOS port is stricter.)
extension CardInput: CustomStringConvertible, CustomDebugStringConvertible {
    var description: String { "CardInput(number=••••, expiry=••/••, cvv=•••)" }
    /// What the debugger's `po` and `debugPrint` show. Same mask.
    var debugDescription: String { description }
}
