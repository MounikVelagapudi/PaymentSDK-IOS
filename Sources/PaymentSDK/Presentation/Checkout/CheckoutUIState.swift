/// Everything the checkout screen shows. The screen just draws this. ≈ Android's `data class CheckoutUiState`.
///
/// A `struct` with `var`s and default values: the view model changes one field at a time
/// (`uiState.cvv = "123"`), which in Swift makes a new copy, just like Kotlin's `state.copy(cvv = "123")`.
struct CheckoutUIState: Equatable {
    let merchantName: String
    var amountInCents: Int64
    var currencyCode: String
    /// The host's order id. For payment intents it comes from the server along with the amount.
    var orderId = ""
    /// Payment intents only: the amount is being fetched from the server. 0 until it arrives.
    var isLoadingPayment = false

    var cardNumber = ""
    var expiryMonth = ""
    var expiryYear = ""
    var cvv = ""

    var cardNumberError: CardFieldError?
    var expiryError: CardFieldError?
    var cvvError: CardFieldError?

    var isProcessing = false
    var paymentError: PaymentError?

    /// Set once the charge succeeds. `CheckoutRoute` sees it and closes the screen with a success result.
    var completedPayment: PaymentReceipt?

    /// e.g. "PaymentSDK 2.1.0 · Sandbox", shown small at the bottom. Test setups only; `nil` for customers.
    var versionBadge: String?
}
