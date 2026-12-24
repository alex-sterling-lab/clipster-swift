import XCTest
@testable import Clipster

final class ResponseTests: XCTestCase {
    func testRealJobSchemaUsesPercentAndNestedPreset() throws {
        let job = try APIResponse.decode(VideoProject.self, data: Fixtures.job, status: 200)
        XCTAssertEqual(job.id, "0123456789")
        XCTAssertEqual(job.style, .words)
        XCTAssertEqual(job.fraction, 0.55)
        XCTAssertEqual(job.lines?.first?.start, 0.1)
        XCTAssertEqual(job.stage, .plan)
        XCTAssertNil(job.durationOut)
    }
    func testOldJobsWithoutOptionsAndLinesStillDecode() throws {
        let job = try APIResponse.decode(VideoProject.self, data: Fixtures.done, status: 200)
        XCTAssertEqual(job.style, .clean)
        XCTAssertEqual(job.resultURL, "files/0123456789/out.mp4")
        XCTAssertEqual(job.durationLabel, "0:12")
    }
    func testNullableAdminQuotaAndProductDurationCap() throws {
        let quota = try APIResponse.decode(UserQuota.self, data: Fixtures.quota, status: 200)
        XCTAssertNil(quota.left)
        XCTAssertFalse(quota.exhausted)
        XCTAssertEqual(quota.maxSeconds, 180)
        XCTAssertEqual(quota.clipLimit, 120)
        XCTAssertEqual(quota.fraction, 1)
    }
    func testCodesTakePrecedenceOverHTTPStatusAndServerLanguage() {
        for (code, status) in [("no_credits", 400), ("TRIAL_LIMIT", 429), ("RETRY_LIMIT", 429), ("NO_SPEECH", 500)] {
            let data = Data("{\"code\":\"\(code)\",\"error\":\"Текст\"}".utf8)
            let error = APIError.response(status: status, data: data)
            XCTAssertEqual(error.code, code)
            XCTAssertEqual(error.localizationKey, "errorCode.\(code)")
            XCTAssertFalse(error.message(language: .en).contains("Текст"))
        }
    }
    func testHTTPFallbackHandlesHTMLResponsesAndUnknownCodes() {
        XCTAssertEqual(APIError.response(status: 404, data: Data("<html>not found</html>".utf8)).localizationKey, "api.notfound")
        let error = APIError.response(status: 401, data: Data(#"{"code":"NEW_CODE","error":"raw"}"#.utf8))
        XCTAssertEqual(error.code, "NEW_CODE")
        XCTAssertEqual(error.localizationKey, "api.auth")
        XCTAssertEqual(APIError.response(status: 507, data: Data()).localizationKey, "api.disk")
    }
    func testMalformedSuccessIsNotAccepted() {
        XCTAssertThrowsError(try APIResponse.decode(VideoProject.self, data: Data("{}".utf8), status: 200)) { error in
            XCTAssertEqual((error as? APIError)?.localizationKey, "ui.invalidResponse")
        }
    }
    func testErrorResponseIsNotDecodedAsSuccess() {
        XCTAssertThrowsError(try APIResponse.decode(UserQuota.self, data: Fixtures.quota, status: 402)) { error in
            XCTAssertEqual((error as? APIError)?.status, 402)
        }
    }
    func testEditValidationTrimsAndUsesServerCodePointLimits() throws {
        let result = try EditBody(title: " Hello ", lines: [.init(i: 0, text: " World ")]).validated()
        XCTAssertEqual(result.title, "Hello")
        XCTAssertEqual(result.lines?.first?.text, "World")
        XCTAssertThrowsError(try EditBody().validated())
        XCTAssertThrowsError(try EditBody(title: " ").validated())
        XCTAssertThrowsError(try EditBody(title: String(repeating: "a", count: 81)).validated())
        XCTAssertThrowsError(try EditBody(lines: [.init(i: 0, text: String(repeating: "a", count: 61))]).validated())
        XCTAssertNoThrow(try EditBody(title: String(repeating: "🙂", count: 80)).validated())
    }
}
