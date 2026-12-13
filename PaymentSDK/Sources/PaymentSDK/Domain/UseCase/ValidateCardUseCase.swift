/// Checks what the customer typed and turns it into `CardDetails` if everything is valid.
struct ValidateCardUseCase: Sendable {

    /// Injected so tests can freeze "today" and check expiry dates reliably.
    /// `@Sendable` on a closure type = the closure is safe to call from any thread (≈ a pure lambda).
    private let currentYearMonth: @Sendable () -> YearMonthValue

    /// Default argument ≈ Kotlin's `= { YearMonthValue.now() }`.
    init(currentYearMonth: @escaping @Sendable () -> YearMonthValue = { YearMonthValue.now() }) {
        // `@escaping`: the closure is stored and used later, not only during this call (Kotlin has no such marker).
        self.currentYearMonth = currentYearMonth
    }

    /// `validateCard(input)` ≈ Kotlin `operator fun invoke(input: CardInput)`.
    func callAsFunction(_ input: CardInput) -> CardValidation {
        let numberError = validateNumber(input.number)
        let expiryError = validateExpiry(month: input.expiryMonth, year: input.expiryYear)
        let cvvError = validateCVV(input.cvv, brand: CardBrand.detect(input.number))

        if numberError != nil || expiryError != nil || cvvError != nil {
            return .invalid(numberError: numberError, expiryError: expiryError, cvvError: cvvError)
        }
        // `if let x = optional` ≈ Kotlin `optional?.let { x -> }`. Both parse because validateExpiry passed.
        guard let month = Int(input.expiryMonth), let year = Int(input.expiryYear) else {
            return .invalid(numberError: nil, expiryError: .invalid, cvvError: nil)
        }
        return .valid(CardDetails(number: input.number, expiryMonth: month, expiryYear: 2000 + year, cvv: input.cvv))
    }

    private func validateNumber(_ number: String) -> CardFieldError? {
        if number.isEmpty { return .required }
        if !number.allSatisfy(\.isASCIIDigit) { return .invalid } // `\.isASCIIDigit` ≈ Kotlin `Char::isDigit`
        if !(13...19).contains(number.count) { return .invalid }
        if !passesLuhnCheck(number) { return .invalid }
        return nil
    }

    private func validateExpiry(month: String, year: String) -> CardFieldError? {
        if month.isEmpty || year.isEmpty { return .required }
        guard let monthNumber = Int(month), (1...12).contains(monthNumber),
              let yearNumber = Int(year), year.count == 2 else {
            return .invalid
        }
        // A card is valid through the last day of its expiry month.
        let expiry = YearMonthValue(year: 2000 + yearNumber, month: monthNumber)
        return expiry < currentYearMonth() ? .expired : nil
    }

    private func validateCVV(_ cvv: String, brand: CardBrand) -> CardFieldError? {
        if cvv.isEmpty { return .required }
        if !cvv.allSatisfy(\.isASCIIDigit) || cvv.count != brand.cvvLength { return .invalid }
        return nil
    }

    /// Luhn checksum, the "check digit" every real card number has. Catches most typos.
    /// From the right: double every second digit (subtract 9 if > 9), then the sum must end in 0.
    private func passesLuhnCheck(_ number: String) -> Bool {
        // `.reversed().enumerated().map { index, char in }` ≈ Kotlin `reversed().mapIndexed { index, char -> }`.
        let sum = number.reversed().enumerated().map { index, char in
            let digit = char.wholeNumberValue ?? 0 // `??` ≈ Kotlin's Elvis `?:`
            guard index % 2 == 1 else { return digit }
            let doubled = digit * 2
            return doubled > 9 ? doubled - 9 : doubled
        }.reduce(0, +) // ≈ `.sum()`
        return sum % 10 == 0
    }
}

extension Character {
    /// Only 0-9. Swift's `isNumber` also accepts digits from other scripts (like "٣"), which a card number can't have.
    var isASCIIDigit: Bool { isASCII && isWholeNumber }
}
