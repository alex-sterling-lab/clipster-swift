import XCTest
@testable import Clipster

final class RequestTests: XCTestCase {
    func testHeadersAndMontagePath() throws {
        for language in [AppLanguage.en, .ru] {
            let request = try RequestFactory(language: language).make("api/jobs", token: "TEST-ONLY")
            XCTAssertEqual(request.url?.absoluteString, "https://sterling.company/montage/api/jobs")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Token"), "TEST-ONLY")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-App-Lang"), language.rawValue)
            XCTAssertNil(request.url?.query)
        }
    }
    func testTrialHasLanguageButNoTokenAndUsesDeviceField() async throws {
        let store = InMemoryKeychain(["device_id": "test-device-123"])
        let transport = StubTransport([.init(data: Data(#"{"key":"TEST-ONLY","left":3,"total":3}"#.utf8), status: 200)])
        let client = ClipsterAPIClient(credentials: CredentialStore(store: store), language: .ru, transport: transport)
        try await client.ensureKey()
        try await client.ensureKey()
        let requests = await transport.captured()
        XCTAssertEqual(requests.count, 1)
        let request = try XCTUnwrap(requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/montage/api/trial")
        XCTAssertNil(request.value(forHTTPHeaderField: "X-Token"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-App-Lang"), "ru")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try JSONDecoder().decode([String: String].self, from: XCTUnwrap(request.httpBody))
        XCTAssertEqual(body, ["device": "test-device-123"])
        let saved = try await store.read("automontage.token")
        XCTAssertEqual(saved, "TEST-ONLY")
    }
    func testRetryAndEditUseExactPOSTPathsAndBody() async throws {
        let transport = StubTransport([.init(data: Fixtures.job, status: 200), .init(data: Fixtures.job, status: 200)])
        let client = ClipsterAPIClient(credentials: CredentialStore(store: InMemoryKeychain(["automontage.token": "TEST-ONLY"])), language: .en, transport: transport)
        _ = try await client.retry("0123456789")
        _ = try await client.edit("0123456789", body: EditBody(title: " Changed ", lines: [.init(i: 0, text: " Caption ")]))
        let requests = await transport.captured()
        XCTAssertEqual(requests.map(\.httpMethod), ["POST", "POST"])
        XCTAssertEqual(requests.map { $0.url!.path }, ["/montage/api/jobs/0123456789/retry", "/montage/api/jobs/0123456789/edit"])
        for request in requests {
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Token"), "TEST-ONLY")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-App-Lang"), "en")
        }
        let body = try JSONDecoder().decode(EditBody.self, from: XCTUnwrap(requests.last?.httpBody))
        XCTAssertEqual(body, EditBody(title: "Changed", lines: [.init(i: 0, text: "Caption")]))
    }
    func testPathsCannotReplaceOriginOrEscapeMount() {
        let factory = RequestFactory(language: .en)
        for path in ["https://example.com/api/jobs", "../api/jobs", "/api/jobs", "//example.com/file.mp4"] {
            XCTAssertThrowsError(try factory.make(path, token: "TEST-ONLY"))
        }
    }
    func testRedirectDoesNotLeakTokenToAnotherOrigin() throws {
        let original = try RequestFactory(language: .ru).make("api/jobs", token: "TEST-ONLY")
        XCTAssertNil(SameOriginDelegate.redirect(URLRequest(url: URL(string: "https://example.com/file.mp4")!), original: original))
        XCTAssertNil(SameOriginDelegate.redirect(URLRequest(url: URL(string: "https://sterling.company/other/file.mp4")!), original: original))
        let accepted = SameOriginDelegate.redirect(URLRequest(url: URL(string: "https://sterling.company/montage/files/0123456789/out.mp4")!), original: original)
        XCTAssertEqual(accepted?.value(forHTTPHeaderField: "X-Token"), "TEST-ONLY")
        XCTAssertEqual(accepted?.value(forHTTPHeaderField: "X-App-Lang"), "ru")
    }
    func testMultipartIsFileBasedAndPreservesVideoBytes() throws {
        let source = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("mov")
        let video = Data(repeating: 0x7F, count: 2_100_000)
        try video.write(to: source)
        defer { try? FileManager.default.removeItem(at: source) }
        let multipart = try MultipartFile.create(video: source, style: .words)
        defer { try? FileManager.default.removeItem(at: multipart.url) }
        let body = try Data(contentsOf: multipart.url)
        XCTAssertNotNil(body.range(of: video))
        let header = String(decoding: body.prefix(400), as: UTF8.self)
        XCTAssertTrue(header.contains("name=\"options\""))
        XCTAssertTrue(header.contains("\"preset\":\"words\""))
        XCTAssertTrue(header.contains("name=\"video\"; filename=\"video.mov\""))
        XCTAssertTrue(header.contains("video/quicktime"))
        XCTAssertNotNil(body.suffix(multipart.boundary.utf8.count + 8).range(of: Data(multipart.boundary.utf8)))
    }
}
