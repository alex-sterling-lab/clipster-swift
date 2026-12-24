import XCTest
@testable import Clipster

@MainActor
private final class ProgressRecorder { var values: [Double] = [] }

@MainActor
final class ViewModelTests: XCTestCase {
    func testEmptyAndPopulatedStatesUseMockOnly() async {
        let empty = VideosViewModel(api: MockClipsterAPIClient(.empty, delay: .zero), defaults: nil)
        await empty.refresh()
        XCTAssertFalse(empty.isLoading)
        XCTAssertTrue(empty.visibleProjects.isEmpty)
        XCTAssertNil(empty.error)
        let populated = VideosViewModel(api: MockClipsterAPIClient(.populated, delay: .zero), defaults: nil)
        await populated.refresh()
        XCTAssertEqual(populated.visibleProjects.count, 3)
        populated.hide(populated.projects[0])
        await populated.refresh()
        XCTAssertEqual(populated.visibleProjects.count, 2)
    }
    func testFailureExitsSkeletonAndSurfacesLocalizedCode() async {
        let model = VideosViewModel(api: MockClipsterAPIClient(.failure, delay: .zero), defaults: nil)
        await model.refresh()
        XCTAssertFalse(model.isLoading)
        XCTAssertEqual(model.error, L10n.text("errorCode.no_credits"))
    }
    func testMockUploadReportsProgressAndFinishesProcessing() async throws {
        let mock = MockClipsterAPIClient(.empty, delay: .zero)
        let progress = ProgressRecorder()
        let id = try await mock.upload(file: URL(fileURLWithPath: "/test-only.mp4"), style: .expert) { progress.values.append($0) }
        XCTAssertEqual(progress.values, [0.1, 0.4, 0.8, 1])
        let first = try await mock.job(id)
        XCTAssertEqual(first.state, .rendering)
        _ = try await mock.job(id)
        let finished = try await mock.job(id)
        XCTAssertEqual(finished.state, .done)
        XCTAssertEqual(finished.style, .expert)
    }
    func testMockRetryAndValidation() async throws {
        let mock = MockClipsterAPIClient(delay: .zero)
        let next = try await mock.retry("2222222222")
        XCTAssertEqual(next.state, .queued)
        XCTAssertEqual(next.style, .expert)
        do { _ = try await mock.edit(next.id, body: EditBody()); XCTFail("Expected validation") }
        catch { XCTAssertEqual((error as? APIError)?.localizationKey, "api.noChanges") }
    }
}
