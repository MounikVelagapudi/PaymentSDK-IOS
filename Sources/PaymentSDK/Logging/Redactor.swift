/// Masks anything sensitive before a log line leaves the SDK. ≈ Android's `Redactor`.
///
/// Every line goes through here, even though the SDK never logs card input on purpose: this is the safety net
/// for mistakes (PCI rule: a full card number must never reach a log). CVVs can't be spotted by pattern (any
/// 3 digits), so the rule there is simpler: card input is never passed to the logger at all.
enum Redactor {

    /// 12 to 19 digits, optionally split by spaces or dashes: what a card number looks like.
    /// **`Regex`** ≈ Kotlin's `Regex`. Built inside the function, so nothing is shared between threads.
    static func redact(_ text: String) -> String {
        // `try!` is safe: the patterns are fixed and tested.
        let cardNumber = try! Regex(#"\b\d(?:[ -]?\d){11,18}\b"#)
        // Keys (pk_/sk_), card tokens (tok_) and payment intent client secrets (pi_..._secret_...).
        let secret = try! Regex(#"\b(pk|sk|tok|pi)_[A-Za-z0-9_\-]+"#)

        let withoutCards = text.replacing(cardNumber) { match in
            let digits = String(text[match.range]).filter(\.isASCIIDigit)
            return "****" + digits.suffix(4)
        }
        return withoutCards.replacing(secret) { match in
            let value = String(withoutCards[match.range])
            let prefix = match.output[1].substring.map(String.init) ?? ""
            // A payment intent id alone (pi_123) is fine to log; its client secret is not.
            if prefix == "pi" && !value.contains("_secret_") { return value }
            return "\(prefix)_***"
        }
    }
}
