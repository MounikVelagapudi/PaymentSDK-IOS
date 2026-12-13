import Foundation

/// 1250 + "USD" -> "$12.50" (in the customer's locale). Uses **`Decimal`** (≈ `BigDecimal`), never `Double`, for money.
/// A top-level function ≈ a Kotlin top-level `internal fun`. `locale: Locale = .current` ≈ `Locale.getDefault()`.
func formatAmount(_ amountInCents: Int64, currencyCode: String, locale: Locale = .current) -> String {
    // 2500 × 10^-2 = 25.00, exactly ≈ `BigDecimal.valueOf(amountInCents, currency.defaultFractionDigits)`.
    let amount = Decimal(sign: .plus, exponent: -fractionDigits(for: currencyCode), significand: Decimal(amountInCents))
    // **`.formatted(.currency(code:))`** ≈ `NumberFormat.getCurrencyInstance(locale)`.
    return amount.formatted(.currency(code: currencyCode).locale(locale))
}

/// How many digits after the decimal point a currency uses: 2 for USD, 0 for JPY.
/// ≈ `Currency.getInstance(code).defaultFractionDigits`. **`NumberFormatter`** is Foundation's older formatter class.
private func fractionDigits(for currencyCode: String) -> Int {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.currencyCode = currencyCode
    return formatter.maximumFractionDigits
}
