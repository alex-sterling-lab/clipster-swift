import XCTest
@testable import Clipster

final class LocalizationTests: XCTestCase {
    func testEveryCatalogKeyHasEnglishAndRussianRuntimeTranslations() throws {
        let testBundle = Bundle(for: Self.self)
        let file = try XCTUnwrap(testBundle.url(forResource: "LocalizationKeys", withExtension: "json"))
        let keys = try JSONDecoder().decode([String].self, from: Data(contentsOf: file))
        XCTAssertGreaterThan(keys.count, 200)
        for language in ["en", "ru"] {
            let path = try XCTUnwrap(testBundle.path(forResource: language, ofType: "lproj"))
            let bundle = try XCTUnwrap(Bundle(path: path))
            for key in keys {
                let value = bundle.localizedString(forKey: key, value: "MISSING", table: "Localizable")
                XCTAssertNotEqual(value, "MISSING", "Missing \(language): \(key)")
                XCTAssertFalse(value.isEmpty, "Empty \(language): \(key)")
            }
        }
    }
    func testExplicitLanguageAndInterpolation() {
        XCTAssertEqual(L10n.text("appName", language: .en), "Clipster")
        XCTAssertEqual(L10n.text("appName", language: .ru), "Синичка")
        XCTAssertEqual(L10n.text("usage.remaining", ["left": "1", "total": "3"], language: .en), "Edits left: 1 of 3")
        XCTAssertEqual(APIError.response(status: 429, data: Data(#"{"code":"RETRY_LIMIT"}"#.utf8)).message(language: .ru), L10n.text("errorCode.RETRY_LIMIT", language: .ru))
    }
}
