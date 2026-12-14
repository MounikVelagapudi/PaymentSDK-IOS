import os

/// The SDK's internal logging entry point. Every type logs through this, never through `print` or `os.Logger`
/// directly. ≈ Android's `SdkLog`.
///
/// It does two things the host's logger shouldn't have to:
/// 1. Drops lines below `level`.
/// 2. Redacts the message, including any error text (see `Redactor`).
/// (Android also catches a throwing host logger; a Swift closure that isn't marked `throws` can't throw.)
struct SdkLog: Sendable {
    let level: PaymentSDKLogLevel
    private let logger: PaymentSDKLogger

    init(level: PaymentSDKLogLevel, logger: @escaping PaymentSDKLogger) {
        self.level = level
        self.logger = logger
    }

    func error(_ message: String, _ error: (any Error)? = nil) {
        // `String(describing:)` ≈ `toString()`. It goes through the Redactor with the rest of the line.
        let full = error.map { "\(message): \(String(describing: $0))" } ?? message
        emit(.error, full)
    }

    func info(_ message: String) { emit(.info, message) }

    func debug(_ message: String) { emit(.debug, message) }

    func isEnabled(_ wanted: PaymentSDKLogLevel) -> Bool {
        wanted != .none && level != .none && wanted <= level
    }

    private func emit(_ wanted: PaymentSDKLogLevel, _ message: String) {
        guard isEnabled(wanted) else { return }
        logger(wanted, Redactor.redact(message))
    }

    /// For tests and code paths with no SDK set up: logs nothing.
    static let none = SdkLog(level: .none, logger: { _, _ in })

    /// Apple's unified log. **`privacy: .private`**: the text shows in Xcode while debugging but is hidden in
    /// logs collected from customers' devices (already redacted anyway; this is a second layer).
    static let osLog: PaymentSDKLogger = { level, message in
        let logger = Logger(subsystem: "com.paymentsdk", category: "PaymentSDK")
        switch level {
        case .error: logger.error("\(message, privacy: .private)")
        case .info: logger.info("\(message, privacy: .private)")
        case .debug: logger.debug("\(message, privacy: .private)")
        case .none: break
        }
    }

    /// `.debug` is lowered to `.info` in Release builds: amounts and flow details have no place in production
    /// logs, whatever the config says. ≈ Android checking `FLAG_DEBUGGABLE`.
    static func effectiveLevel(_ requested: PaymentSDKLogLevel, isDebugBuild: Bool = SdkLog.isDebugBuild) -> PaymentSDKLogLevel {
        requested == .debug && !isDebugBuild ? .info : requested
    }

    /// Swift packages are compiled with the host app's configuration, so `DEBUG` is set exactly when the app's is.
    static var isDebugBuild: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }
}
