/// The card network, detected from the first digits. Decides how long the CVV must be.
///
/// Swift `enum` with a computed property ≈ Kotlin `enum class CardBrand(val cvvLength: Int)`.
/// No access keyword = **`internal`** (Swift's default): only code inside this package can see it.
enum CardBrand {
    case visa, mastercard, amex, discover, unknown

    /// Amex uses a 4-digit CVV, every other brand 3. (A `switch` must cover every case, like `when` on an enum.)
    var cvvLength: Int {
        switch self {
        case .amex: 4
        case .visa, .mastercard, .discover, .unknown: 3
        }
    }

    /// Detects the brand from the card number's first digits.
    /// `static func` ≈ a function in Kotlin's `companion object`.
    static func detect(_ number: String) -> CardBrand {
        // `guard ... else { return }` ≈ Kotlin's `val x = ... ?: return UNKNOWN`.
        guard let firstTwo = Int(number.prefix(2)), let firstFour = Int(number.prefix(4)) else { return .unknown }
        if number.hasPrefix("4") { return .visa }
        if (51...55).contains(firstTwo) || (2221...2720).contains(firstFour) { return .mastercard }
        if firstTwo == 34 || firstTwo == 37 { return .amex }
        if number.hasPrefix("6011") || number.hasPrefix("65") { return .discover }
        return .unknown
    }
}
