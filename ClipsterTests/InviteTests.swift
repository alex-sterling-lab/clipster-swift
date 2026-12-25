import XCTest
@testable import Clipster

final class InviteTests: XCTestCase {
    func testStatusDecodes() throws {
        let data = Data(#"{"code":"K7M2QX","invited":0,"max":5,"bonus":3,"url":"https://apps.apple.com/app/id6846178685","can_redeem":false,"pending":true}"#.utf8)
        let value = try APIResponse.decode(InviteStatus.self, data: data, status: 200)
        XCTAssertTrue(value.pending)
        XCTAssertFalse(value.canRedeem)
    }

    func testInviteErrorCodeIsLocalized() {
        let error = APIError.response(status: 409, data: Data(#"{"code":"INVITE_OWN","error":"x"}"#.utf8))
        XCTAssertEqual(error.message(language: .ru), L10n.text("errorCode.INVITE_OWN", language: .ru))
    }
}
