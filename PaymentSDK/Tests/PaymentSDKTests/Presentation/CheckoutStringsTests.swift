import Foundation
import Testing
@testable import PaymentSDK

/// Checks the string catalog is bundled and read (≈ checking `R.string` resolves): if it weren't,
/// the screen would show raw keys like "paymentsdk.cancel".
struct CheckoutStringsTests {

    private let english = CheckoutStrings(locale: Locale(identifier: "en_US"))

    @Test func stringsComeFromTheCatalog() {
        #expect(english.cancel == "Cancel")
        #expect(english.payAmount("$25.00") == "Pay $25.00")
        #expect(english.paymentError(.networkUnavailable)
            == "We couldn't reach the payment server. Try again; you won't be charged twice.")
    }

    @Test func fieldErrorsUseTheRightMessage() {
        #expect(english.fieldError(nil, invalidMessage: "x") == nil)
        #expect(english.fieldError(.invalid, invalidMessage: "x") == "x")
        #expect(english.fieldError(.expired, invalidMessage: "x") == "This card has expired")
    }

    // MARK: 1.6.0 locale

    @Test func anAppLocaleReadsFromThatLanguagesFolder() {
        #expect(english.bundle.bundleURL.lastPathComponent == "en.lproj")
    }

    @Test func aLanguageTheSDKDoesNotShipFallsBackToEnglishText() {
        // Only English ships today (same as Android). French text would need a French translation in the catalog.
        let french = CheckoutStrings(locale: Locale(identifier: "fr_FR"))
        #expect(french.cancel == "Cancel")
    }

    @Test func amountsUseTheAppLocaleEvenWithoutATranslation() {
        // Formats don't need a translation: Foundation knows every locale's number style.
        let french = CheckoutStrings(locale: Locale(identifier: "fr_FR"))
        #expect(english.amount(2500, currencyCode: "USD") == "$25.00")
        #expect(french.amount(2500, currencyCode: "EUR").hasPrefix("25,00")) // "25,00 €" (the space type varies)
    }

    @Test func noAppLocaleMeansThePhonesLanguage() {
        let phone = CheckoutStrings(locale: nil)
        #expect(phone.locale == .current)
        #expect(phone.bundle == .module)
    }
}
