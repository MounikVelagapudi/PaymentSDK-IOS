import Testing
@testable import PaymentSDK

/// Mirrors Android's `CheckoutViewModelTest`: real use cases + the fake server, no mocks.
///
/// **`@MainActor`** on the suite: the tests run on the main thread, like the view model
/// (≈ `MainDispatcherRule` + `runTest(dispatcher)`).
@MainActor
struct CheckoutViewModelTests {

    /// Counts how many idempotency keys were made. A `final class` so the closure below shares one counter.
    private final class KeyCounter { var count = 0 }
    private let keys = KeyCounter()
    private let viewModel: CheckoutViewModel

    /// Runs before each test ≈ JUnit's `@Before` (a fresh suite instance is made per test).
    init() {
        let keys = self.keys
        let repository = PaymentRepositoryImpl(api: FakePaymentAPI(latency: .milliseconds(50)))
        viewModel = CheckoutViewModel(
            request: PaymentRequest(orderId: "order-1", amountInCents: 2500),
            merchantName: "Movie Night Tickets",
            validateCard: ValidateCardUseCase(currentYearMonth: { YearMonthValue(year: 2027, month: 6) }),
            payWithCard: PayWithCardUseCase(repository: repository),
            loadPaymentIntent: LoadPaymentIntentUseCase(repository: repository),
            payPaymentIntent: PayPaymentIntentUseCase(repository: repository),
            newIdempotencyKey: { keys.count += 1; return "key-\(keys.count)" }
        )
    }

    private func enterCard(_ number: String) {
        viewModel.onCardNumberChange(number)
        viewModel.onExpiryMonthChange("12")
        viewModel.onExpiryYearChange("30")
        viewModel.onCvvChange("123")
    }

    /// Waits for the running payment to finish ≈ `advanceUntilIdle()`.
    private func waitForPayment() async {
        await viewModel.paymentTask?.value
    }

    @Test("invalid input shows field errors and does not start a payment")
    func invalidInput() {
        viewModel.onPayClick()

        let state = viewModel.uiState
        #expect(state.cardNumberError == .required)
        #expect(state.expiryError == .required)
        #expect(state.cvvError == .required)
        #expect(!state.isProcessing)
        #expect(viewModel.paymentTask == nil)
    }

    @Test("typing strips non-digits so formatted pastes still work")
    func stripsNonDigits() {
        viewModel.onCardNumberChange("4242 4242-4242 4242")
        #expect(viewModel.uiState.cardNumber == TestCards.visa)
    }

    @Test("typing clears that field's error")
    func typingClearsError() {
        viewModel.onPayClick()
        viewModel.onCvvChange("1")
        #expect(viewModel.uiState.cvvError == nil)
        #expect(viewModel.uiState.cardNumberError == .required)
    }

    @Test("successful payment shows processing and then completes")
    func success() async {
        enterCard(TestCards.visa)

        viewModel.onPayClick()
        #expect(viewModel.uiState.isProcessing)

        await waitForPayment()
        #expect(!viewModel.uiState.isProcessing)
        #expect(viewModel.uiState.completedPayment?.cardLast4 == "4242")
        #expect(viewModel.uiState.completedPayment?.creditsEarned == 25)
    }

    @Test("declined card shows an error and lets the customer try again")
    func declined() async {
        enterCard(FakePaymentAPI.declinedCard)

        viewModel.onPayClick()
        await waitForPayment()

        let state = viewModel.uiState
        #expect(state.paymentError == .cardDeclined)
        #expect(state.completedPayment == nil)
        #expect(!state.isProcessing)
    }

    @Test("a decline makes a new idempotency key for the next attempt")
    func declineMakesNewKey() async {
        enterCard(FakePaymentAPI.declinedCard)
        let keysBefore = keys.count

        viewModel.onPayClick()
        await waitForPayment()

        #expect(keys.count == keysBefore + 1)
    }

    @Test("retry after a lost response succeeds without double charging")
    func lostResponseRetry() async {
        enterCard(FakePaymentAPI.lostResponseCard)

        viewModel.onPayClick()
        await waitForPayment()
        #expect(viewModel.uiState.paymentError == .networkUnavailable)
        let keysAfterFirstTry = keys.count

        viewModel.onPayClick() // the customer taps "Pay" again
        await waitForPayment()

        // Succeeds because the retry reused the idempotency key; the fake server returned the original charge.
        #expect(viewModel.uiState.completedPayment != nil)
        #expect(keys.count == keysAfterFirstTry) // no new key was made for the retry
    }

    @Test("double tap while processing starts only one payment")
    func doubleTap() async {
        enterCard(TestCards.visa)
        let keysBefore = keys.count

        viewModel.onPayClick()
        let firstTask = viewModel.paymentTask
        viewModel.onPayClick()
        #expect(viewModel.paymentTask == firstTask) // the second tap didn't start another payment

        await waitForPayment()
        #expect(viewModel.uiState.completedPayment != nil)
        #expect(keys.count == keysBefore) // no new attempt was started
    }

    @Test("typing while processing is ignored")
    func inputsLockedWhileProcessing() async {
        enterCard(TestCards.visa)
        viewModel.onPayClick()

        viewModel.onCvvChange("999")

        #expect(viewModel.uiState.cvv == "123")
        await waitForPayment()
    }

    @Test("a full payment logged at debug never contains the card number, CVV or token")
    func loggingNeverLeaksCardData() async throws {
        let recorder = SdkLogTests.Recorder()
        let log = SdkLog(level: .debug, logger: recorder.logger)
        let repository = PaymentRepositoryImpl(api: FakePaymentAPI(latency: .zero), log: log)
        let loggedViewModel = CheckoutViewModel(
            request: PaymentRequest(orderId: "order-9", amountInCents: 2500),
            merchantName: "Movie Night Tickets",
            validateCard: ValidateCardUseCase(currentYearMonth: { YearMonthValue(year: 2027, month: 6) }),
            payWithCard: PayWithCardUseCase(repository: repository),
            loadPaymentIntent: LoadPaymentIntentUseCase(repository: repository),
            payPaymentIntent: PayPaymentIntentUseCase(repository: repository),
            log: log,
            versionBadge: "PaymentSDK test · Sandbox"
        )

        loggedViewModel.onCardNumberChange(TestCards.visa)
        loggedViewModel.onExpiryMonthChange("12")
        loggedViewModel.onExpiryYearChange("30")
        loggedViewModel.onCvvChange("987")
        loggedViewModel.onPayClick()
        await loggedViewModel.paymentTask?.value

        let all = recorder.lines.map(\.1).joined(separator: "\n")
        #expect(all.contains("Payment approved"))
        #expect(all.contains("order-9"))
        #expect(!all.contains(TestCards.visa))
        #expect(!all.contains("987"))
        #expect(all.firstMatch(of: try Regex("tok_[A-Za-z0-9]")) == nil)
        #expect(loggedViewModel.uiState.versionBadge == "PaymentSDK test · Sandbox")
    }
}
