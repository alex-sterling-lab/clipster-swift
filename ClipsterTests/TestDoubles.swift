import Foundation
@testable import Clipster

actor InMemoryKeychain: KeychainStoreProtocol {
    private var values: [String: String]
    private var unreadable = false
    init(_ values: [String: String] = [:]) { self.values = values }
    func setUnreadable(_ value: Bool) { unreadable = value }
    func read(_ key: String) throws -> String? {
        if unreadable { throw KeychainFailure(status: -25308) }
        return values[key]
    }
    func write(_ value: String, for key: String) { values[key] = value }
    func delete(_ key: String) { values[key] = nil }
}

actor StubTransport: HTTPTransport {
    struct Response: Sendable { let data: Data; let status: Int }
    private var responses: [Response]
    private var requests: [URLRequest] = []
    init(_ responses: [Response]) { self.responses = responses }
    func captured() -> [URLRequest] { requests }
    func data(for request: URLRequest) throws -> (Data, Int) {
        requests.append(request)
        guard !responses.isEmpty else { throw URLError(.notConnectedToInternet) }
        let next = responses.removeFirst()
        return (next.data, next.status)
    }
    func download(for request: URLRequest) throws -> (URL, Int) { throw URLError(.unsupportedURL) }
}

enum Fixtures {
    static let quota = Data(#"{"kind":"admin","left":null,"total":null,"max_sec":180,"whatsapp":"+971500000000"}"#.utf8)
    static let job = Data(#"{"id":"0123456789","name":"video.mp4","state":"planning","stage":"plan","stage_text":"Cutting pauses","progress":55,"pct":55,"error":null,"created":"2026-12-23T12:00:00Z","duration_in":18.4,"duration_out":null,"title":null,"editing":false,"result_url":null,"orig_url":"files/0123456789/in.mp4","options":{"preset":"words","zoom":true},"lines":[{"i":0,"text":"Hello","start":0.1,"end":1.2}],"usage":null,"language":"en"}"#.utf8)
    static let done = Data(#"{"id":"0123456789","name":"video.mp4","state":"done","stage":"done","stage_text":"Done","progress":100,"pct":100,"error":null,"created":"2026-12-23T12:00:00Z","duration_in":18.4,"duration_out":12.1,"title":"Hello","editing":false,"result_url":"files/0123456789/out.mp4","orig_url":"files/0123456789/in.mp4"}"#.utf8)
}

actor TrialGateTransport: HTTPTransport {
    private var trial: CheckedContinuation<(Data, Int), any Error>?
    private var started = false
    private var waiter: CheckedContinuation<Void, Never>?
    func waitForTrial() async {
        if started { return }
        await withCheckedContinuation { waiter = $0 }
    }
    func releaseTrial() {
        trial?.resume(returning: (Data(#"{"key":"TRIAL-TEST"}"#.utf8), 200))
        trial = nil
    }
    func data(for request: URLRequest) async throws -> (Data, Int) {
        if request.url?.path.hasSuffix("/trial") == true {
            return try await withCheckedThrowingContinuation {
                trial = $0
                started = true
                waiter?.resume()
                waiter = nil
            }
        }
        return (Fixtures.quota, 200)
    }
    func download(for request: URLRequest) throws -> (URL, Int) { throw URLError(.unsupportedURL) }
}
