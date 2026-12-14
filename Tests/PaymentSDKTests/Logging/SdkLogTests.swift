import Foundation
import Testing
@testable import PaymentSDK

/// Mirrors Android's `SdkLogTest`.
struct SdkLogTests {

    /// Collects lines. A `final class` with a lock so the `@Sendable` logger closure can append safely.
    final class Recorder: @unchecked Sendable {
        private let lock = NSLock()
        private var storage: [(PaymentSDKLogLevel, String)] = []
        var lines: [(PaymentSDKLogLevel, String)] { lock.withLock { storage } }
        var logger: PaymentSDKLogger { { level, message in self.lock.withLock { self.storage.append((level, message)) } } }
    }

    @Test("lines below the chosen level are dropped")
    func levels() {
        let recorder = Recorder()
        let log = SdkLog(level: .info, logger: recorder.logger)

        log.error("e")
        log.info("i")
        log.debug("d")

        #expect(recorder.lines.map(\.0) == [.error, .info])
        #expect(recorder.lines.map(\.1) == ["e", "i"])
    }

    @Test("none logs nothing, not even errors")
    func none() {
        let recorder = Recorder()
        SdkLog(level: .none, logger: recorder.logger).error("e")
        #expect(recorder.lines.isEmpty)
    }

    @Test("messages and error text are redacted before the host sees them")
    func redacts() {
        struct Boom: Error, CustomStringConvertible { var description: String { "failed for 4242424242424242 with pk_test_abc" } }
        let recorder = Recorder()

        SdkLog(level: .error, logger: recorder.logger).error("tokenize 4242424242424242 failed", Boom())

        #expect(recorder.lines.single == "tokenize ****4242 failed: failed for ****4242 with pk_***")
    }

    @Test("debug is lowered to info in Release builds, other levels are kept")
    func releaseSafety() {
        #expect(SdkLog.effectiveLevel(.debug, isDebugBuild: false) == .info)
        #expect(SdkLog.effectiveLevel(.debug, isDebugBuild: true) == .debug)
        #expect(SdkLog.effectiveLevel(.error, isDebugBuild: false) == .error)
        #expect(!SdkLog(level: .info, logger: { _, _ in }).isEnabled(.debug))
    }

    @Test("logging defaults to errors only, through the unified log")
    func configDefaults() {
        let config = PaymentSDKConfig(merchantName: "Shop")
        #expect(config.logLevel == .error)
        #expect(config.logger == nil)
    }
}

private extension Array where Element == (PaymentSDKLogLevel, String) {
    var single: String? { count == 1 ? self[0].1 : nil }
}
