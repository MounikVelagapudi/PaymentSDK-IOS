import Foundation
import os

/// The sandbox's copy of the server's payment intents. `PaymentSDKSandbox` plays the merchant's backend and
/// creates them; `FakePaymentAPI` plays the payment server and reads and pays them.
/// Same rules as the real server: 15 minute expiry, paid only once. ≈ Android's `SandboxIntentStore`.
///
/// A `final class` with a lock (not an `actor`) so `PaymentSDKSandbox` can stay synchronous, like Android's.
final class SandboxIntentStore: Sendable {

    struct Intent: Sendable, Equatable {
        let id: String
        let clientSecret: String
        let orderId: String
        let amountInCents: Int64
        let currency: String
        let expiresAt: Date
        var succeeded = false
        var transactionId: String?
        var cardLast4: String?
    }

    static let timeToLive: TimeInterval = 15 * 60

    /// One per process, like one server: the "backend" and the SDK must see the same intents.
    static let shared = SandboxIntentStore()

    /// **`@Sendable`** closure = safe to call from any thread. Injectable so tests can move the clock.
    private let now: @Sendable () -> Date
    private let intents = OSAllocatedUnfairLock<[String: Intent]>(initialState: [:]) // ≈ ConcurrentHashMap

    init(now: @escaping @Sendable () -> Date = { Date() }) {
        self.now = now
    }

    func create(orderId: String, amountInCents: Int64, currency: String) -> Intent {
        let id = "pi_" + UUID().uuidString.prefix(12).lowercased()
        let intent = Intent(
            id: id,
            clientSecret: "\(id)_secret_\(UUID().uuidString.lowercased())",
            orderId: orderId,
            amountInCents: amountInCents,
            currency: currency,
            expiresAt: now().addingTimeInterval(Self.timeToLive)
        )
        intents.withLock { $0[id] = intent }
        return intent
    }

    func byId(_ id: String) -> Intent? {
        intents.withLock { $0[id] }
    }

    func byClientSecret(_ clientSecret: String) -> Intent? {
        let id = clientSecret.components(separatedBy: "_secret_")[0]
        guard let intent = byId(id), intent.clientSecret == clientSecret else { return nil }
        return intent
    }

    func isExpired(_ intent: Intent) -> Bool {
        now() >= intent.expiresAt
    }

    func markSucceeded(id: String, transactionId: String, cardLast4: String) {
        intents.withLock {
            $0[id]?.succeeded = true
            $0[id]?.transactionId = transactionId
            $0[id]?.cardLast4 = cardLast4
        }
    }
}
