@testable import PaymentSDK // **`@testable import`**: tests can see `internal` code ≈ tests in the same Gradle module

/// Shared test data ≈ Android's `object TestCards`. An `enum` with no cases = a namespace.
enum TestCards {
    static let visa = "4242424242424242"
    static let amex = "378282246310005"

    static func validInput(number: String = visa, month: String = "12", year: String = "30", cvv: String = "123") -> CardInput {
        CardInput(number: number, expiryMonth: month, expiryYear: year, cvv: cvv)
    }

    static func card(number: String = visa) -> CardDetails {
        CardDetails(number: number, expiryMonth: 12, expiryYear: 2030, cvv: "123")
    }
}
