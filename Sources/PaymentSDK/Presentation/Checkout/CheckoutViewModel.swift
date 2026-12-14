import Foundation
import Observation

/// Holds the checkout screen's state and reacts to what the customer does. ≈ Android's `CheckoutViewModel`.
///
/// - **`@MainActor`** ≈ `Dispatchers.Main`: every property and method runs on the main (UI) thread.
/// - **`@Observable`** ≈ `StateFlow` + `collectAsState()`: SwiftUI redraws whatever reads `uiState`
///   whenever it changes. No `MutableStateFlow`/`asStateFlow()` pair needed.
/// - **`final class`** ≈ a Kotlin class (Kotlin classes are final by default; Swift ones aren't).
///
/// Card data lives only in memory here, on purpose: it's never written to disk. If iOS kills the app,
/// the customer types the card again.
@MainActor
@Observable
final class CheckoutViewModel {

    /// **`private(set)`**: anyone can read it, only this class can change it ≈ `_uiState` + public `uiState`.
    private(set) var uiState: CheckoutUIState

    /// The running payment, so tests can `await viewModel.paymentTask?.value` (≈ `advanceUntilIdle()`).
    /// **`@ObservationIgnored`**: changing it doesn't redraw the screen (it isn't UI state).
    @ObservationIgnored private(set) var paymentTask: Task<Void, Never>?

    /// Loading the payment intent's amount, so tests can `await viewModel.loadTask?.value`.
    @ObservationIgnored private(set) var loadTask: Task<Void, Never>?

    @ObservationIgnored private let request: PaymentRequest
    @ObservationIgnored private let validateCard: ValidateCardUseCase
    @ObservationIgnored private let payWithCard: PayWithCardUseCase
    @ObservationIgnored private let loadPaymentIntent: LoadPaymentIntentUseCase
    @ObservationIgnored private let payPaymentIntent: PayPaymentIntentUseCase
    @ObservationIgnored private let newIdempotencyKey: () -> String
    @ObservationIgnored private let log: SdkLog

    /// One key per payment attempt. Kept after a network error (we don't know if the charge happened,
    /// so a retry must be recognised as the SAME payment). Replaced after a decline or when the card changes.
    @ObservationIgnored private var idempotencyKey: String

    init(
        request: PaymentRequest,
        merchantName: String,
        validateCard: ValidateCardUseCase,
        payWithCard: PayWithCardUseCase,
        loadPaymentIntent: LoadPaymentIntentUseCase,
        payPaymentIntent: PayPaymentIntentUseCase,
        newIdempotencyKey: @escaping () -> String = { UUID().uuidString }, // ≈ UUID.randomUUID().toString()
        log: SdkLog = .none,
        versionBadge: String? = nil
    ) {
        self.log = log
        self.request = request
        self.validateCard = validateCard
        self.payWithCard = payWithCard
        self.loadPaymentIntent = loadPaymentIntent
        self.payPaymentIntent = payPaymentIntent
        self.newIdempotencyKey = newIdempotencyKey
        self.idempotencyKey = newIdempotencyKey()
        self.uiState = CheckoutUIState(
            merchantName: merchantName,
            amountInCents: request.amountInCents,
            currencyCode: request.currencyCode,
            orderId: request.orderId
        )
        uiState.versionBadge = versionBadge
        // Never the client secret itself: it's what lets someone pay this intent.
        log.info("Checkout opened for \(request.clientSecret != nil ? "payment intent" : "order \(request.orderId)")")
        if let clientSecret = request.clientSecret {
            loadIntent(clientSecret)
        }

        // TODO(you, 2.1.0 payment methods), same plan as Android's CheckoutViewModel: show only
        //  (methods the server allows for this intent) ∩ (PaymentSDKConfig.allowedPaymentMethods).
        //  1. Server (shared with Android, so do it ONCE): add `allowedPaymentMethods` to the payment intent and
        //     return it from /v1/payment_intents/retrieve.
        //  2. SDK: pass `config.allowedPaymentMethods` into this init, read the server's list in `loadIntent`,
        //     intersect them (**`Set.intersection`** ≈ Kotlin's `intersect`; nil config = no filter) and put the result
        //     in `CheckoutUIState`. If it's empty, finish with `.failed(.invalidRequest)`.
        //  3. Only `.card` works today, so drop `.applePay` until it's built.
        //  4. The server must re-check the method on /confirm too: never trust the phone's choice alone.
    }

    // MARK: - Typing (`// MARK:` adds a heading to Xcode's file outline ≈ a region comment)

    func onCardNumberChange(_ value: String) {
        // `{ $0.cardNumber = ... }`: `$0` is the closure's first argument ≈ Kotlin's `it`.
        onInputChange { $0.cardNumber = Self.digits(value, max: 19); $0.cardNumberError = nil }
    }

    func onExpiryMonthChange(_ value: String) {
        onInputChange { $0.expiryMonth = Self.digits(value, max: 2); $0.expiryError = nil }
    }

    func onExpiryYearChange(_ value: String) {
        onInputChange { $0.expiryYear = Self.digits(value, max: 2); $0.expiryError = nil }
    }

    func onCvvChange(_ value: String) {
        onInputChange { $0.cvv = Self.digits(value, max: 4); $0.cvvError = nil }
    }

    // MARK: - Paying

    func onPayClick() {
        // Ignore double taps, and never pay before the server has said how much.
        if uiState.isProcessing || uiState.amountInCents <= 0 { return }

        let input = CardInput(
            number: uiState.cardNumber,
            expiryMonth: uiState.expiryMonth,
            expiryYear: uiState.expiryYear,
            cvv: uiState.cvv
        )
        switch validateCard(input) {
        case let .invalid(numberError, expiryError, cvvError):
            uiState.cardNumberError = numberError
            uiState.expiryError = expiryError
            uiState.cvvError = cvvError
        case .valid(let card):
            pay(card)
        }
    }

    private func pay(_ card: CardDetails) {
        uiState.isProcessing = true
        uiState.paymentError = nil
        // **`Task { }`** ≈ `viewModelScope.launch { }`. It inherits `@MainActor`, so the state updates below
        // happen on the main thread. `[key = idempotencyKey]` copies the key in at launch time.
        paymentTask = Task { [key = idempotencyKey] in
            let outcome = if let clientSecret = request.clientSecret {
                // The server charges the intent's own amount; this one is only for the receipt.
                await payPaymentIntent(card: card, clientSecret: clientSecret, amountInCents: uiState.amountInCents, idempotencyKey: key)
            } else {
                await payWithCard(
                    card: card,
                    amountInCents: request.amountInCents,
                    currencyCode: request.currencyCode,
                    idempotencyKey: key
                )
            }
            switch outcome {
            case .success(let receipt):
                log.info("Payment approved, transaction \(receipt.transactionId), order \(uiState.orderId)")
                uiState.isProcessing = false
                uiState.completedPayment = receipt
            // TODO(you, 2.1.0 Processing), same plan as Android's CheckoutViewModel. Today a network error just
            //  shows "try again". Add this:
            //  - Count retries that failed with `.networkUnavailable` for the SAME idempotency key.
            //  - After a few (e.g. 3), stop and finish checkout with `.processing(.init(orderId: uiState.orderId))`,
            //    because the charge MAY have gone through. Never make a new key here: that could charge twice.
            //  - Same if the server ever answers "processing" (bank still deciding): add a `.processing` case to
            //    `PaymentError`, and a field in `CheckoutUIState` that `CheckoutRoute` turns into the result
            //    (it already does that for `completedPayment` → `.success`).
            //  The host app then asks its backend, which knows the truth from the signed webhook.
            case .failure(let error):
                log.info("Payment not completed: \(error), order \(uiState.orderId)")
                if error != .networkUnavailable {
                    idempotencyKey = newIdempotencyKey() // final answer: the next attempt is a new payment
                }
                uiState.isProcessing = false
                uiState.paymentError = error
            }
        }
    }

    private func loadIntent(_ clientSecret: String) {
        uiState.isLoadingPayment = true
        uiState.paymentError = nil
        loadTask = Task {
            switch await loadPaymentIntent(clientSecret: clientSecret) {
            case .success(let intent):
                log.debug("Payment intent loaded: order \(intent.orderId), \(intent.amountInCents) \(intent.currencyCode) (cents)")
                uiState.amountInCents = intent.amountInCents
                uiState.currencyCode = intent.currencyCode
                uiState.orderId = intent.orderId
                uiState.isLoadingPayment = false
            case .failure(let error):
                log.info("Payment intent could not be loaded: \(error)")
                uiState.isLoadingPayment = false
                uiState.paymentError = error
            }
        }
    }

    /// `(inout CheckoutUIState) -> Void`: a closure that may change the state it's given in place
    /// (**`inout`** ≈ passing a mutable reference). Used like Kotlin's `_uiState.update { it.copy(...) }`.
    private func onInputChange(_ change: (inout CheckoutUIState) -> Void) {
        if uiState.isProcessing { return } // inputs are locked while charging
        idempotencyKey = newIdempotencyKey() // different card details = a new payment attempt
        change(&uiState) // `&` marks an `inout` argument
        uiState.paymentError = nil
    }

    /// Keeps only 0-9, at most `max` of them, so pasting "4242 4242-4242 4242" still works.
    private static func digits(_ value: String, max: Int) -> String {
        String(value.filter(\.isASCIIDigit).prefix(max))
    }
}
