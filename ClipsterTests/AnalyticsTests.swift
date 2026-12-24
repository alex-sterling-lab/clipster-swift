import XCTest
@testable import Clipster

private final class Outbox: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [URLRequest] = []
    var requests: [URLRequest] { lock.withLock { stored } }
    func add(_ request: URLRequest) { lock.withLock { stored.append(request) } }
}

final class AnalyticsTests: XCTestCase {
    private let suite = "AnalyticsTests"
    private var defaults: UserDefaults { UserDefaults(suiteName: suite)! }
    override func setUp() { defaults.removePersistentDomain(forName: suite) }
    override func tearDown() { defaults.removePersistentDomain(forName: suite) }

    func testWithoutRealKeyOrWhenDisabledNothingIsSentOrStored() {
        let outbox = Outbox()
        Analytics(key: "placeholder", defaults: defaults) { outbox.add($0) }.track(.appOpen)
        Analytics(key: "phc_test", enabled: false, defaults: defaults) { outbox.add($0) }.track(.appOpen)
        XCTAssertTrue(outbox.requests.isEmpty)
        XCTAssertNil(defaults.string(forKey: "analyticsInstallID"))
    }

    func testPayloadIsAnonymousAndClosed() throws {
        let outbox = Outbox()
        let analytics = Analytics(key: "phc_test", defaults: defaults) { outbox.add($0) }
        analytics.track(.generateTapped(.words))
        analytics.track(.editFailed(code: "free-form server text"))
        let payloads = try outbox.requests.map { request in
            try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        }
        XCTAssertEqual(payloads.count, 2)
        XCTAssertEqual(outbox.requests[0].url?.absoluteString, "https://eu.i.posthog.com/capture/")
        XCTAssertEqual(Set(payloads[0].keys), ["api_key", "event", "distinct_id", "timestamp", "properties"])
        XCTAssertEqual(payloads[0]["event"] as? String, "generate_tapped")
        XCTAssertEqual(payloads[0]["distinct_id"] as? String, payloads[1]["distinct_id"] as? String)
        XCTAssertNotNil(UUID(uuidString: payloads[0]["distinct_id"] as? String ?? ""))
        let first = try XCTUnwrap(payloads[0]["properties"] as? [String: Any])
        XCTAssertEqual(Set(first.keys), ["style", "app", "app_version", "app_build", "language",
                                         "$process_person_profile", "$geoip_disable"])
        XCTAssertEqual(first["app"] as? String, "clipster")
        XCTAssertEqual(first["$process_person_profile"] as? Bool, false)
        XCTAssertEqual(first["$geoip_disable"] as? Bool, true)
        XCTAssertEqual((payloads[1]["properties"] as? [String: Any])?["code"] as? String, "UNKNOWN_ERROR")
    }

    func testPrivacyManifestIsBundled() {
        XCTAssertNotNil(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
    }
}
