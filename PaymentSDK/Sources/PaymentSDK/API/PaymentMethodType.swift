/// Ways a customer can pay inside checkout. Added in 1.6.0. ≈ Android's `enum class PaymentMethodType`.
///
/// Simple-English rule (same as Android): the SERVER decides which methods a payment allows (the merchant's backend
/// sets it on the payment intent). The app can only HIDE some of them with
/// ``PaymentSDKConfig/allowedPaymentMethods``; it can never switch one on that the server didn't allow.
/// Why: if the app could add methods, a tampered app could pick a cheaper or riskier way to pay.
///
/// **`CaseIterable`** gives `PaymentMethodType.allCases` (every case in a list) ≈ Kotlin's `entries`.
public enum PaymentMethodType: Sendable, Hashable, CaseIterable {

    /// Card typed into the SDK's own screen, then turned into a token by our server. Works today.
    case card

    /// **Apple Pay** wallet. NOT built yet. ≈ Android's `GOOGLE_PAY`: each platform has its OWN wallet, so this is
    /// one of the few places where the two SDKs differ on purpose. The shared contract is "a wallet method".
    ///
    /// TODO(you): when you add it, Apple Pay (**PassKit**, `PKPaymentRequest`) hands the SDK an already-encrypted
    ///  payment token, so our server would receive that token instead of a card number. Checkout must hide this
    ///  option until it works.
    case applePay
}
