import Foundation
import os
import Testing
@testable import PaymentSDK

/// Checkout paying a payment intent: the amount comes from the "server", never from the app.
/// Mirrors Android's `CheckoutViewModelPaymentIntentTest`.
@MainActor
struct CheckoutViewModelPaymentIntentTests {

    /// A clock the test can move forward. The lock makes it `Sendable` for the store's `now` closure.
    private let clock = OSAllocatedUnfairLock(initialState: Date(timeIntervalSince1970: 1_000))
    private let intents: SandboxIntentStore

    init() {
        let clock = self.clock
        intents = SandboxIntentStore(now: { clock.withLock { $0 } })
    }

    private func viewModel(for clientSecret: String) -> CheckoutViewModel {
        let api = FakePaymentAPI(latency: .milliseconds(10), publishableKey: PaymentSDKSandbox.publishableKey, intents: intents)
        let repository = PaymentRepositoryImpl(api: api)
        return CheckoutViewModel(
            request: .forPaymentIntent(clientSecret: clientSecret),
            merchantName: "Movie Night Tickets",
            validateCard: ValidateCardUseCase(currentYearMonth: { YearMonthValue(year: 2027, month: 6) }),
            payWithCard: PayWithCardUseCase(repository: repository),
            loadPaymentIntent: LoadPaymentIntentUseCase(repository: repository),
            payPaymentIntent: PayPaymentIntentUseCase(repository: repository)
        )
    }

    private func enterCard(_ viewModel: CheckoutViewModel, number: String = TestCards.visa) {
        viewModel.onCardNumberChange(number)
        viewModel.onExpiryMonthChange("12")
        viewModel.onExpiryYearChange("30")
        viewModel.onCvvChange("123")
    }

    @Test("shows the server's amount and order id, then pays the intent")
    func paysTheIntent() async {
        let intent = intents.create(orderId: "sale-7", amountInCents: 1798, currency: "USD")
        let viewModel = viewModel(for: intent.clientSecret)
        #expect(viewModel.uiState.isLoadingPayment)

        await viewModel.loadTask?.value
        #expect(viewModel.uiState.amountInCents == 1798)
        #expect(viewModel.uiState.orderId == "sale-7")

        enterCard(viewModel)
        viewModel.onPayClick()
        await viewModel.paymentTask?.value

        #expect(viewModel.uiState.completedPayment?.amountInCents == 1798)
        #expect(intents.byId(intent.id)?.succeeded == true)
    }

    @Test("an expired intent can't be paid")
    func expired() async {
        let intent = intents.create(orderId: "sale-7", amountInCents: 1798, currency: "USD")
        clock.withLock { $0 += SandboxIntentStore.timeToLive }
        let viewModel = viewModel(for: intent.clientSecret)

        await viewModel.loadTask?.value
        #expect(viewModel.uiState.paymentError == .paymentUnavailable)

        enterCard(viewModel)
        viewModel.onPayClick()
        await viewModel.paymentTask?.value
        #expect(viewModel.uiState.completedPayment == nil)
    }

    @Test("an intent that was already paid is not charged again")
    func alreadyPaid() async {
        let intent = intents.create(orderId: "sale-7", amountInCents: 1798, currency: "USD")
        let first = viewModel(for: intent.clientSecret)
        await first.loadTask?.value
        enterCard(first)
        first.onPayClick()
        await first.paymentTask?.value

        let second = viewModel(for: intent.clientSecret)
        await second.loadTask?.value

        #expect(second.uiState.paymentError == .paymentUnavailable)
    }
}
