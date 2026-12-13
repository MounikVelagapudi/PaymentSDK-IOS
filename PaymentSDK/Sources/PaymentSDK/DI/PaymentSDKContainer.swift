/// Hand-written dependency injection: the one place where the SDK's objects get created.
/// ≈ Android's `PaymentSDKContainer`.
///
/// Why no DI framework (≈ Hilt)? An SDK shouldn't make every host app use (or upgrade) one.
///
/// `final class ...: Sendable` = safe to share between threads, because every property is an immutable `let`
/// of a `Sendable` type (the compiler checks this).
final class PaymentSDKContainer: Sendable {
    let config: PaymentSDKConfig
    let validateCard: ValidateCardUseCase
    let payWithCard: PayWithCardUseCase
    let loadPaymentIntent: LoadPaymentIntentUseCase
    let payPaymentIntent: PayPaymentIntentUseCase

    init(config: PaymentSDKConfig) {
        self.config = config
        // The only place that knows which server we talk to. Nothing else in the SDK changes.
        // (Swift has no `by lazy` for `let`s in a Sendable class; these objects are cheap, so they're built here.)
        let api: any PaymentAPI = switch config.environment.kind {
        case .sandbox: FakePaymentAPI(publishableKey: config.publishableKey)
        case .remote(let baseURL): URLSessionPaymentAPI(baseURL: baseURL, publishableKey: config.publishableKey)
        }
        let repository = PaymentRepositoryImpl(api: api)
        self.validateCard = ValidateCardUseCase()
        self.payWithCard = PayWithCardUseCase(repository: repository)
        self.loadPaymentIntent = LoadPaymentIntentUseCase(repository: repository)
        self.payPaymentIntent = PayPaymentIntentUseCase(repository: repository)
    }
}
