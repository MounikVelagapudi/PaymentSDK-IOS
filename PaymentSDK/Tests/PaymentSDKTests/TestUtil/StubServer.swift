import Foundation
import os
@testable import PaymentSDK

/// A fake server for tests ≈ OkHttp's **MockWebServer**: queue answers with `enqueue`, then check what the SDK
/// sent with `takeRequest`. Nothing goes over the network: `StubURLProtocol` intercepts every request.
///
/// Each `StubServer` has its own made-up host name, so tests can run **in parallel** (Swift Testing's default)
/// without seeing each other's requests.
final class StubServer: Sendable {

    /// What one queued answer looks like.
    enum Response: Sendable {
        /// An HTTP answer with a status code and a body ≈ `MockResponse.Builder().code(..).body(..)`.
        case http(status: Int, body: String = "")
        /// The network fails, e.g. `.timedOut` or `.networkConnectionLost` ≈ `SocketEffect.ShutdownConnection`.
        case failure(URLError.Code)
    }

    /// What the SDK sent ≈ MockWebServer's `RecordedRequest`.
    struct RecordedRequest: Sendable {
        let method: String
        let path: String
        let headers: [String: String]
        let body: Data

        /// The JSON body as a dictionary, to check single fields.
        var jsonBody: [String: Any] {
            (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:]
        }
    }

    private struct State {
        var queue: [Response] = []
        var requests: [RecordedRequest] = []
    }

    let host = "stub-\(UUID().uuidString.lowercased()).test"
    private let state = OSAllocatedUnfairLock(initialState: State())

    init() {
        StubURLProtocol.register(self)
    }

    /// The base URL to give the SDK. Deliberately WITHOUT a trailing slash: the SDK must handle that.
    var baseURL: URL { URL(string: "https://\(host)/api")! }

    /// A `URLSession` whose requests all go to `StubURLProtocol` instead of the network.
    /// Uses the SDK's own `makeSession`, so tests run against the production configuration.
    func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self] // ≈ adding an interceptor that short-circuits
        return URLSessionPaymentAPI.makeSession(configuration: configuration)
    }

    func enqueue(_ response: Response) {
        state.withLock { $0.queue.append(response) }
    }

    /// The oldest request not taken yet ≈ `server.takeRequest()`.
    func takeRequest() -> RecordedRequest? {
        state.withLock { $0.requests.isEmpty ? nil : $0.requests.removeFirst() }
    }

    /// Called by `StubURLProtocol`: records the request and hands back the next queued answer.
    fileprivate func handle(_ request: RecordedRequest) -> Response {
        state.withLock { state in
            state.requests.append(request)
            return state.queue.isEmpty ? .http(status: 500, body: "no response queued") : state.queue.removeFirst()
        }
    }
}

/// **`URLProtocol`**: a hook that can answer a `URLSession`'s requests itself instead of using the network.
/// ≈ an OkHttp `Interceptor` that never calls `chain.proceed()`.
///
/// **`@unchecked Sendable`**: "trust me, this is thread-safe". Needed because `URLProtocol` is an old
/// Objective-C class the compiler can't check. Each instance handles one request, so it's safe.
final class StubURLProtocol: URLProtocol, @unchecked Sendable {

    private static let servers = OSAllocatedUnfairLock<[String: StubServer]>(initialState: [:])

    static func register(_ server: StubServer) {
        servers.withLock { $0[server.host] = server }
    }

    /// **`override class func`** = overriding a static method (Swift allows that for `class` methods).
    /// "Can you handle this request?" Yes, all of them.
    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    /// Called when the request starts. We answer through `client`, the object URLSession listens to.
    override func startLoading() {
        guard let url = request.url, let host = url.host(),
              let server = Self.servers.withLock({ $0[host] }) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
            return
        }
        let recorded = StubServer.RecordedRequest(
            method: request.httpMethod ?? "GET",
            path: url.path(),
            headers: request.allHTTPHeaderFields ?? [:],
            body: request.httpBody ?? Self.readAll(request.httpBodyStream)
        )
        switch server.handle(recorded) {
        case let .http(status, body):
            let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json"]
            )!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        }
    }

    override func stopLoading() {}

    /// URLSession often moves the body into a stream before it reaches a `URLProtocol`; this reads it back.
    private static func readAll(_ stream: InputStream?) -> Data {
        guard let stream else { return Data() }
        stream.open()
        defer { stream.close() } // **`defer`** runs when the function exits ≈ a `finally` block
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}
