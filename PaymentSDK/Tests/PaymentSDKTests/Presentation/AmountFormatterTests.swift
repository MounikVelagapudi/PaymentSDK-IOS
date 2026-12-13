import Foundation
import Testing
@testable import PaymentSDK

struct AmountFormatterTests {

    @Test func formatsCentsAsDollars() {
        #expect(formatAmount(1250, currencyCode: "USD", locale: Locale(identifier: "en_US")) == "$12.50")
    }

    @Test func respectsCurrenciesWithoutCents() {
        #expect(formatAmount(500, currencyCode: "JPY", locale: Locale(identifier: "en_US")) == "¥500")
    }

    @Test func noRoundingErrorsOnLargeAmounts() {
        #expect(formatAmount(123_456_789_01, currencyCode: "USD", locale: Locale(identifier: "en_US")) == "$123,456,789.01")
    }
}
