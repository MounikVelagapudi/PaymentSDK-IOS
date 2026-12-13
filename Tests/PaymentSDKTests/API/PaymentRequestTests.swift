import Foundation
import Testing
@testable import PaymentSDK

/// Mirrors Android's PaymentRequestTest.
struct PaymentRequestTests {

    @Test func paymentIntentRequestNeverPrintsItsClientSecret() {
        let request = PaymentRequest.forPaymentIntent(clientSecret: "pi_123_secret_abc")

        #expect(!String(describing: request).contains("secret_abc"))
        #expect(!String(reflecting: request).contains("secret_abc"))
        #expect(request.clientSecret == "pi_123_secret_abc")
    }

    // Exit tests: each runs in a fresh process (macOS only), so `PaymentSDK` is guaranteed not initialized there.
    #if os(macOS)
    @Test func aSecretKeyInTheAppConfigFailsFast() async {
        await #expect(processExitsWith: .failure) {
            _ = PaymentSDKConfig(merchantName: "Shop", publishableKey: "sk_test_sandbox")
        }
    }

    @Test func headlessLookupBeforeInitializeReturnsAStableErrorCode() async {
        await #expect(processExitsWith: .success) {
            let result = await PaymentSDK.retrievePaymentIntent(clientSecret: "pi_123_secret_abc")
            exit(result == .failed(.init(code: "not_initialized")) ? EXIT_SUCCESS : EXIT_FAILURE)
        }
    }

    @Test func sandboxHelperRefusesAnythingButTheSandboxSecretKey() async {
        await #expect(processExitsWith: .failure) {
            _ = PaymentSDKSandbox.createPaymentIntent(
                secretKey: PaymentSDKSandbox.publishableKey, orderId: "o-1", amountInCents: 100
            )
        }
    }
    #endif
}
