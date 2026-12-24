#if DEBUG
import SwiftUI

// Deterministic simulator fixtures; never construct the production API or credential store.
enum DebugUIScreen: String {
    case videosEmpty = "videos-empty"
    case videosGrid = "videos-grid"
    case newSource = "new-source"
    case newSelected = "new-selected"
    case accessKey = "access-key"

    static var current: Self? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-uiScreen"), arguments.indices.contains(index + 1) else { return nil }
        return Self(rawValue: arguments[index + 1])
    }

    @MainActor func makeModel() -> VideosViewModel {
        let populated = self == .videosGrid
        let model = VideosViewModel(api: MockClipsterAPIClient(populated ? .populated : .empty, delay: .zero), defaults: nil)
        model.projects = populated ? MockClipsterAPIClient.samples : []
        model.quota = MockClipsterAPIClient.quota
        model.isLoading = false
        model.showingKey = self == .accessKey
        return model
    }
}

struct DebugUIScreenView: View {
    let screen: DebugUIScreen
    let model: VideosViewModel

    var body: some View {
        switch screen {
        case .videosEmpty, .videosGrid, .accessKey:
            VideosView(model: model)
        case .newSource:
            NavigationStack { NewVideoView(model: model, mediaSourcesEnabled: false) }
        case .newSelected:
            NavigationStack {
                NewVideoView(model: model, initialMedia: selectedMedia, mediaSourcesEnabled: false)
            }
        }
    }

    private var selectedMedia: SelectedMedia {
        // Metadata is fixed for screenshots; playback uses only the bundled local clip.
        SelectedMedia(url: SelectedMedia.preview().url, duration: 15, bytes: 19_500_000, thumbnail: nil)
    }
}
#endif
