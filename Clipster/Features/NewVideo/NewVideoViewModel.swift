import Foundation
import Observation

@MainActor
@Observable
final class NewVideoViewModel {
    var media: SelectedMedia?
    var style: EditingStyle = .clean
    var error: String?
    var inspecting = false
    private let inspector = MediaInspector()
    init(media: SelectedMedia? = nil, style: EditingStyle = .clean) { self.media = media; self.style = style }
    func select(_ url: URL) async {
        inspecting = true
        error = nil
        defer { inspecting = false }
        do {
            let next = try await inspector.inspect(url)
            try Task.checkCancellation()
            if let previous = media?.url, previous != url { MediaFiles.removeSelected(previous) }
            media = next
        } catch is CancellationError { MediaFiles.removeSelected(url) }
        catch { self.error = L10n.text("errors.checkVideo"); MediaFiles.removeSelected(url) }
    }
}
