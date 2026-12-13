import Foundation
import Testing
@testable import PaymentSDK

/// Mirrors Android's PaymentSDKConfigTest.
struct PaymentSDKConfigTests {

    @Test func sandboxIsTheDefault() {
        #expect(PaymentSDKConfig(merchantName: "Shop").environment == .sandbox)
    }

    @Test func remoteEnvironmentRefusesPlainHTTP() {
        #expect(!PaymentSDKEnvironment.isAllowedBaseURL(URL(string: "http://payments.example.com/")!))
    }

    @Test func remoteEnvironmentAcceptsHTTPS() {
        #expect(PaymentSDKEnvironment.isAllowedBaseURL(URL(string: "https://payments.example.com/")!))
    }

    @Test func plainHTTPIsAllowedOnlyForAServerOnYourOwnMac() {
        #expect(PaymentSDKEnvironment.isAllowedBaseURL(URL(string: "http://localhost:8080/")!))
        #expect(PaymentSDKEnvironment.isAllowedBaseURL(URL(string: "http://127.0.0.1:8080/")!))
        #expect(!PaymentSDKEnvironment.isAllowedBaseURL(URL(string: "http://localhost.evil.com/")!))
        #expect(!PaymentSDKEnvironment.isAllowedBaseURL(URL(string: "http://127.0.0.1.evil.com/")!))
    }

    @Test func initializeMakesTheSDKReady() {
        PaymentSDK.initialize(config: PaymentSDKConfig(merchantName: "Shop"))
        #expect(PaymentSDK.isInitialized)
        #expect(PaymentSDK.container?.config.merchantName == "Shop")
    }

    // MARK: 2.0.0 options (mirror Android's tests for appearance, locale, allowedPaymentMethods)

    @Test func newOptionsDefaultToTheSDKsOwnBehaviour() {
        let config = PaymentSDKConfig(merchantName: "Shop")
        #expect(config.appearance == .default)
        #expect(config.appearance.colorMode == .system)
        #expect(config.appearance.primaryColorRGB == nil)
        #expect(config.locale == nil)                // nil = the phone's language
        #expect(config.allowedPaymentMethods == nil) // nil = everything the server allows
    }

    @Test func the1_5_0WayOfCreatingAConfigStillCompiles() {
        // Source compatibility: an app written for 1.5.0 builds unchanged with 2.0.0.
        let config = PaymentSDKConfig(merchantName: "Shop", environment: .sandbox, publishableKey: "pk_test_sandbox")
        #expect(config.publishableKey == "pk_test_sandbox")
    }

    @Test func appKeepsWhatItSets() {
        let config = PaymentSDKConfig(
            merchantName: "Shop",
            appearance: PaymentSDKAppearance(colorMode: .dark, primaryColorRGB: 0x6200EE, cornerRadius: 12),
            locale: Locale(identifier: "fr_FR"),
            allowedPaymentMethods: [.card]
        )
        #expect(config.appearance.colorMode == .dark)
        #expect(config.appearance.primaryColorRGB == 0x6200EE)
        #expect(config.appearance.cornerRadius == 12)
        #expect(config.locale?.identifier == "fr_FR")
        #expect(config.allowedPaymentMethods == [.card])
    }

    @Test func processingCarriesTheOrderIdSoTheAppCanAskItsBackend() {
        let result = PaymentResult.processing(.init(orderId: "order-1"))
        guard case .processing(let processing) = result else {
            Issue.record("expected .processing")
            return
        }
        #expect(processing.orderId == "order-1")
        #expect(result != .cancelled) // `Hashable` gives `==` for free
    }

    @Test func successDefaultsMatchAndroid() {
        let success = PaymentResult.Success(transactionId: "txn_1", amountInCents: 2500, cardLast4: "4242")
        #expect(success.creditsEarned == 0)
        #expect(success.orderId == "")
    }

    // "Exit tests" check that a precondition stops the program (like assertThrows on Android).
    // They need a separate process, which only works on the Mac (`swift test`), not in the iOS Simulator.
    #if os(macOS)
    @Test func blankMerchantNameIsRejected() async {
        await #expect(processExitsWith: .failure) { _ = PaymentSDKConfig(merchantName: " ") }
    }

    @Test func remoteEnvironmentWithPlainHTTPStopsTheApp() async {
        await #expect(processExitsWith: .failure) {
            _ = PaymentSDKEnvironment.remote(baseURL: URL(string: "http://payments.example.com/")!)
        }
    }

    @Test func emptyPaymentMethodListIsRejected() async {
        await #expect(processExitsWith: .failure) { _ = PaymentSDKConfig(merchantName: "Shop", allowedPaymentMethods: []) }
    }

    @Test func invalidAppearanceIsRejected() async {
        await #expect(processExitsWith: .failure) { _ = PaymentSDKAppearance(cornerRadius: -1) }
    }

    @Test func argbColorByMistakeIsRejected() async {
        // Android takes ARGB (0xFF6200EE); iOS takes RGB (0x6200EE). Copying the Android number must fail loudly.
        await #expect(processExitsWith: .failure) { _ = PaymentSDKAppearance(primaryColorRGB: 0xFF6200EE) }
    }

    @Test func invalidPaymentRequestsAreRejected() async {
        await #expect(processExitsWith: .failure) { _ = PaymentRequest(orderId: " ", amountInCents: 100) }
        await #expect(processExitsWith: .failure) { _ = PaymentRequest(orderId: "o", amountInCents: 0) }
        await #expect(processExitsWith: .failure) { _ = PaymentRequest(orderId: "o", amountInCents: 1, currencyCode: "US") }
    }
    #endif
}
