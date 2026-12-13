import Foundation
import SwiftUI

/// Every text the checkout screen shows, read from `Resources/Localizable.xcstrings`, in ONE chosen language.
/// ≈ Android's `res/values/strings.xml` + `stringResource(R.string.paymentsdk_...)`.
///
/// **`String(localized:bundle:)`** looks the key up in a **string catalog** (`.xcstrings`, ≈ strings.xml for
/// every language in one file). **`Bundle.module`** is this package's own resources (≈ the library's `R` class),
/// so the SDK never reads the host app's strings. Keys start with `paymentsdk.` like Android's `resourcePrefix`.
///
/// **Why this is a value with a `bundle`, not static functions (1.6.0):** `String(localized:bundle:)` always picks
/// the PHONE's language. To honour ``PaymentSDKConfig/locale`` we look up the language's own folder inside the SDK
/// (`fr.lproj`, `en.lproj`...: the compiled catalog has one per language) and read strings from THAT.
/// ≈ Android's `createConfigurationContext(config.setLocale(locale))`, which makes `getString` use another language.
struct CheckoutStrings: Sendable {

    /// The language folder strings are read from (or the whole SDK bundle when following the phone).
    let bundle: Bundle
    /// The locale amounts are formatted in ("$25.00" vs "25,00 $US").
    let locale: Locale

    /// `locale: nil` = follow the phone, exactly as before 1.6.0.
    init(locale: Locale?) {
        guard let locale else {
            self.bundle = .module
            self.locale = .current
            return
        }
        self.locale = locale
        self.bundle = Self.languageBundle(for: locale, in: .module)
    }

    /// The phone's language and formats. Used by previews and when the app sets no locale.
    static let phone = CheckoutStrings(locale: nil)

    /// The best language the SDK ships for `locale`, or the SDK's default (English) if it doesn't ship that language.
    /// **`Bundle.preferredLocalizations(from:forPreferences:)`** is Apple's own matching ("fr_CA" → "fr", "pt_BR"
    /// → "pt-BR" or "pt"), the same rules iOS uses to pick an app's language ≈ Android's resource qualifier matching.
    static func languageBundle(for locale: Locale, in bundle: Bundle) -> Bundle {
        let best = Bundle.preferredLocalizations(from: bundle.localizations, forPreferences: [locale.identifier]).first
        guard let best, let path = bundle.path(forResource: best, ofType: "lproj"), let languageBundle = Bundle(path: path)
        else { return bundle }
        return languageBundle
    }

    // MARK: Texts

    var cancel: String { text("paymentsdk.cancel") }
    var total: String { text("paymentsdk.total") }
    var cardNumber: String { text("paymentsdk.card_number") }
    var expiryMonth: String { text("paymentsdk.expiry_month") }
    var expiryYear: String { text("paymentsdk.expiry_year") }
    var cvv: String { text("paymentsdk.cvv") }
    var processing: String { text("paymentsdk.processing") }
    var privacyCover: String { text("paymentsdk.privacy_cover") }

    /// "Pay $25.00". String interpolation in a localized key becomes a placeholder (≈ `%1$s`).
    func payAmount(_ amount: String) -> String {
        String(localized: "paymentsdk.pay_amount \(amount)", bundle: bundle, locale: locale)
    }

    /// The message for one field's error. `invalidMessage` differs per field, like Android's `fieldErrorText`.
    func fieldError(_ error: CardFieldError?, invalidMessage: String) -> String? {
        switch error {
        case nil: nil
        case .required: text("paymentsdk.error_required")
        case .invalid: invalidMessage
        case .expired: text("paymentsdk.error_expired")
        }
    }

    var cardNumberInvalid: String { text("paymentsdk.error_card_number_invalid") }
    var expiryInvalid: String { text("paymentsdk.error_expiry_invalid") }
    var cvvInvalid: String { text("paymentsdk.error_cvv_invalid") }

    /// ≈ Android's `paymentErrorText(error)`.
    func paymentError(_ error: PaymentError) -> String {
        switch error {
        case .cardDeclined: text("paymentsdk.error_declined")
        case .networkUnavailable: text("paymentsdk.error_network")
        case .paymentUnavailable: text("paymentsdk.error_payment_unavailable")
        case .unknown: text("paymentsdk.error_unknown")
        }
    }

    /// An amount in this locale: 2500 + "USD" → "$25.00" (en_US) or "25,00 $US" (fr_FR).
    func amount(_ amountInCents: Int64, currencyCode: String) -> String {
        formatAmount(amountInCents, currencyCode: currencyCode, locale: locale)
    }

    /// **`String.LocalizationValue`** is the type of a localized key ≈ an `@StringRes Int`.
    private func text(_ key: String.LocalizationValue) -> String {
        String(localized: key, bundle: bundle, locale: locale)
    }
}

extension EnvironmentValues {
    /// The strings for the checkout screen, handed to every view inside it ≈ `LocalContext.current.getString(...)`
    /// after the Activity's language was changed. Defaults to the phone's language.
    @Entry var checkoutStrings: CheckoutStrings = .phone
}
