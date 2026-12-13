import Foundation

/// Which payment server PaymentSDK talks to: ``sandbox`` or ``remote(baseURL:)``.
/// ≈ Android's `sealed interface PaymentSDKEnvironment` with `Sandbox` / `Remote(baseUrl)`.
///
/// This is a `struct` with static members, not an `enum`, on purpose: adding a case to a public enum
/// would break every host app that `switch`es over it. Call sites still read like an enum: `.sandbox`.
/// **`Equatable`** gives `==` ≈ the `equals()` a `data object`/`data class` generates.
public struct PaymentSDKEnvironment: Sendable, Equatable {

    /// The real choice, kept `internal` so apps can't `switch` over it. Enum with an **associated value**
    /// (`remote(baseURL:)`) ≈ a sealed class whose subclass holds data.
    enum Kind: Equatable {
        case sandbox
        case remote(baseURL: URL)
    }

    let kind: Kind

    /// Offline, in-memory test server. No network and no real money.
    /// Use the sandbox test cards listed in the README. ≈ `PaymentSDKEnvironment.Sandbox`.
    public static let sandbox = PaymentSDKEnvironment(kind: .sandbox)

    /// A real payment server, e.g. `https://payments.example.com/`. ≈ `PaymentSDKEnvironment.Remote(baseUrl)`.
    ///
    /// Must be HTTPS, because card data never travels in plain text. The one exception is a server on your
    /// own Mac during development: `http://localhost:8080/` (what the iOS Simulator uses).
    public static func remote(baseURL: URL) -> PaymentSDKEnvironment {
        precondition(
            isAllowedBaseURL(baseURL),
            "baseURL must use https:// (plain http:// is only allowed for localhost / 127.0.0.1)"
        )
        return PaymentSDKEnvironment(kind: .remote(baseURL: baseURL))
    }

    /// `Set<String>` ≈ Kotlin `setOf(...)`. **`private`** = only this type can see it.
    private static let localHosts: Set<String> = ["localhost", "127.0.0.1"]

    /// HTTPS anywhere, or plain HTTP to this Mac only. `internal` so tests can call it directly.
    static func isAllowedBaseURL(_ url: URL) -> Bool {
        // **`guard let ... else { return false }`** unwraps optionals or leaves early ≈ `val x = y ?: return false`.
        guard let scheme = url.scheme?.lowercased(), let host = url.host()?.lowercased(), !host.isEmpty else {
            return false
        }
        // Comparing the parsed host (not the start of the string) also rejects "http://localhost.evil.com".
        return scheme == "https" || (scheme == "http" && localHosts.contains(host))
    }
}
