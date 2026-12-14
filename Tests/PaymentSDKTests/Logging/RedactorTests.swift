import Testing
@testable import PaymentSDK

/// Mirrors Android's `RedactorTest`.
struct RedactorTests {

    @Test("card numbers keep only the last 4 digits, with or without separators")
    func cardNumbers() {
        #expect(Redactor.redact("card 4242424242424242") == "card ****4242")
        #expect(Redactor.redact("card 4242 4242 4242 4242") == "card ****4242")
        #expect(Redactor.redact("card 3782-822463-10005") == "card ****0005")
    }

    @Test("keys, tokens and client secrets are masked")
    func secrets() {
        let line = Redactor.redact("key pk_test_abc sk_live_xyz token tok_1a2b3c secret pi_123_secret_9f8e")
        #expect(line == "key pk_*** sk_*** token tok_*** secret pi_***")
    }

    @Test("a payment intent id alone is kept, it identifies the payment without letting anyone pay it")
    func intentIdKept() {
        #expect(Redactor.redact("loaded pi_123abc") == "loaded pi_123abc")
    }

    @Test("short numbers like amounts and HTTP codes are left alone")
    func shortNumbers() {
        #expect(Redactor.redact("HTTP 502 for 2500 cents") == "HTTP 502 for 2500 cents")
    }

    @Test("nothing that looks like a full card number survives")
    func noFullNumbers() throws {
        let line = Redactor.redact("a 5555555555554444 b 4000056655665556 c 6011111111111117")
        #expect(line.firstMatch(of: try Regex(#"\d{12,}"#)) == nil)
    }
}
