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
    /// The one logger the whole SDK uses. Added in 2.1.0.
    let log: SdkLog

    init(config: PaymentSDKConfig) {
        self.config = config
        let log = SdkLog(level: SdkLog.effectiveLevel(config.logLevel), logger: config.logger ?? SdkLog.osLog)
        self.log = log
        // The only place that knows which server we talk to. Nothing else in the SDK changes.
        // (Swift has no `by lazy` for `let`s in a Sendable class; these objects are cheap, so they're built here.)
        let api: any PaymentAPI = switch config.environment.kind {
        case .sandbox: FakePaymentAPI(publishableKey: config.publishableKey)
        case .remote(let baseURL): URLSessionPaymentAPI(baseURL: baseURL, publishableKey: config.publishableKey)
        }
        let repository = PaymentRepositoryImpl(api: api, log: log)
        self.validateCard = ValidateCardUseCase()
        self.payWithCard = PayWithCardUseCase(repository: repository)
        self.loadPaymentIntent = LoadPaymentIntentUseCase(repository: repository)
        self.payPaymentIntent = PayPaymentIntentUseCase(repository: repository)
    }

    /// "Sandbox" or the server's host, for log lines and the version badge.
    var environmentName: String {
        switch config.environment.kind {
        case .sandbox: "Sandbox"
        case .remote(let baseURL): baseURL.host() ?? baseURL.absoluteString
        }
    }

    /// Shown at the bottom of checkout so testers can see which SDK version they're on, e.g.
    /// "PaymentSDK 2.1.0 · Sandbox". Only for test setups (the sandbox, or `.debug` logging, which a Release build
    /// can't have). `nil` = real customers: show nothing. ≈ Android's `versionBadge`.
    var versionBadge: String? {
        let isTestSetup = config.environment == .sandbox || log.level == .debug
        return isTestSetup ? "PaymentSDK \(PaymentSDK.version) · \(environmentName)" : nil
    }
}
