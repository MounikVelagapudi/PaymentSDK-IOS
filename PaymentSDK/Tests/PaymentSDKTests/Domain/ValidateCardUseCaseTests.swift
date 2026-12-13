import Testing // **Swift Testing**: Apple's test framework ≈ JUnit. `@Test` ≈ `@Test`, `#expect` ≈ `assert...`
@testable import PaymentSDK

/// Mirrors Android's `ValidateCardUseCaseTest`.
/// A `struct` test suite: Swift Testing creates a fresh instance for every test ≈ JUnit's new instance per test.
struct ValidateCardUseCaseTests {

    // "Today" is frozen at June 2027 so the tests never start failing as time passes.
    private let validateCard = ValidateCardUseCase(currentYearMonth: { YearMonthValue(year: 2027, month: 6) })

    /// `@Test("...")` gives the test a readable name ≈ Kotlin's backtick test names.
    @Test("valid card returns card details with full year")
    func validCard() {
        // `guard case .valid(let card) = result else { ... }` ≈ `result as CardValidation.Valid` with a check.
        guard case .valid(let card) = validateCard(TestCards.validInput()) else {
            Issue.record("expected a valid card") // ≈ `fail("...")`
            return
        }
        #expect(card.number == TestCards.visa) // ≈ assertEquals(TestCards.VISA, card.number)
        #expect(card.expiryMonth == 12)
        #expect(card.expiryYear == 2030)
    }

    @Test("empty fields are required")
    func emptyFields() {
        let result = validateCard(TestCards.validInput(number: "", month: "", year: "", cvv: ""))
        #expect(result == .invalid(numberError: .required, expiryError: .required, cvvError: .required))
    }

    @Test("card number with a typo fails the Luhn check")
    func luhnTypo() {
        #expect(numberError(validateCard(TestCards.validInput(number: "4242424242424241"))) == .invalid)
    }

    @Test("letters in the card number are invalid")
    func lettersInNumber() {
        #expect(numberError(validateCard(TestCards.validInput(number: "4242abcd42424242"))) == .invalid)
    }

    @Test("month outside 1 to 12 is invalid")
    func monthOutOfRange() {
        #expect(expiryError(validateCard(TestCards.validInput(month: "13"))) == .invalid)
    }

    @Test("card that expired last month is expired")
    func expiredLastMonth() {
        #expect(expiryError(validateCard(TestCards.validInput(month: "05", year: "27"))) == .expired)
    }

    @Test("card expiring this month is still valid")
    func expiringThisMonth() {
        // `if case .valid = x` checks the case without unpacking it ≈ `x is CardValidation.Valid`.
        if case .valid = validateCard(TestCards.validInput(month: "06", year: "27")) {} else {
            Issue.record("expected valid")
        }
    }

    @Test("amex needs a 4 digit cvv")
    func amexCVV() {
        let threeDigits = validateCard(TestCards.validInput(number: TestCards.amex, cvv: "123"))
        let fourDigits = validateCard(TestCards.validInput(number: TestCards.amex, cvv: "1234"))
        #expect(cvvError(threeDigits) == .invalid)
        if case .valid = fourDigits {} else { Issue.record("expected valid") }
    }

    @Test("visa needs a 3 digit cvv")
    func visaCVV() {
        #expect(cvvError(validateCard(TestCards.validInput(cvv: "1234"))) == .invalid)
    }

    @Test("card details never print the full number or cvv")
    func maskedDescription() {
        let card = TestCards.card()
        // `String(describing:)` ≈ `toString()`, `String(reflecting:)` ≈ what the debugger shows,
        // `dump(_:to:)` lists every property (≈ a reflection-based printer).
        var dumped = ""
        dump(card, to: &dumped)
        for printed in [String(describing: card), String(reflecting: card), "\(card)", dumped] {
            #expect(!printed.contains(TestCards.visa))
            #expect(!printed.contains("123"))
        }
    }

    @Test("typed card input never prints the number or cvv")
    func maskedInput() {
        let printed = String(describing: TestCards.validInput())
        #expect(!printed.contains(TestCards.visa))
        #expect(!printed.contains("123"))
    }

    // Small helpers: pull one field's error out of an `.invalid` result.
    private func numberError(_ result: CardValidation) -> CardFieldError? {
        if case .invalid(let error, _, _) = result { error } else { nil }
    }

    private func expiryError(_ result: CardValidation) -> CardFieldError? {
        if case .invalid(_, let error, _) = result { error } else { nil }
    }

    private func cvvError(_ result: CardValidation) -> CardFieldError? {
        if case .invalid(_, _, let error) = result { error } else { nil }
    }
}
