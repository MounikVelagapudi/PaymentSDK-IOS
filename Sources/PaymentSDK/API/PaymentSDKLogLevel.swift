/// How much PaymentSDK writes to its logger. Added in 2.1.0. ≈ Android's `enum class PaymentSDKLogLevel`.
///
/// Each level includes the ones above it: `.info` also logs errors, `.debug` logs everything.
/// Recommended: `#if DEBUG .debug #else .error #endif`.
///
/// Safety: in a Release build the SDK lowers `.debug` to `.info` by itself, so a forgotten debug setting can't ship.
/// Card numbers, CVVs, tokens and keys are never logged at any level.
/// **`Int` raw values + `Comparable`** let the SDK write `level <= chosen`.
public enum PaymentSDKLogLevel: Int, Sendable, Comparable, CustomStringConvertible {
    /// Nothing at all.
    case none = 0
    /// Only failures: network errors, server errors, unexpected responses. The default.
    case error = 1
    /// Plus the main steps: SDK set up, checkout opened, payment approved or declined.
    case info = 2
    /// Plus details useful while integrating (amounts, intent loading). Debug builds only.
    case debug = 3

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    public var description: String {
        switch self {
        case .none: "NONE"
        case .error: "ERROR"
        case .info: "INFO"
        case .debug: "DEBUG"
        }
    }
}

/// Where PaymentSDK sends its log lines. Added in 2.1.0. ≈ Android's `fun interface PaymentSDKLogger`.
///
/// The SDK doesn't pick a logging library for you: pass a closure that forwards lines to your own
/// (OSLog, Crashlytics, Datadog...). Without one, the SDK writes to Apple's unified log (`os.Logger`,
/// subsystem `com.paymentsdk`), visible in Xcode's console and Console.app.
///
/// ```swift
/// logger: { level, message in
///     if level == .error { Crashlytics.crashlytics().log(message) }
///     print("[PaymentSDK] \(message)")
/// }
/// ```
///
/// Every message you receive is already redacted: card numbers cut to the last 4 digits, and keys, tokens and
/// client secrets masked. Errors are folded into the message (Swift errors carry no stack trace).
/// **`@Sendable`**: the closure may be called from any thread; keep it quick.
public typealias PaymentSDKLogger = @Sendable (_ level: PaymentSDKLogLevel, _ message: String) -> Void
