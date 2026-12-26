#if DEBUG
import SwiftUI

// Deterministic simulator fixtures; never construct the production API or credential store.
enum DebugUIScreen: String {
    case videosEmpty = "videos-empty"
    case videosGrid = "videos-grid"
    case newSource = "new-source"
    case newSelected = "new-selected"
    case accessKey = "access-key"
    // App Store screenshot fixtures.
    case shotResult = "shot-result"
    case shotStyle = "shot-style"
    case shotProcessing = "shot-processing"
    case shotEdit = "shot-edit"
    case shotFree = "shot-free"

    static var current: Self? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-uiScreen"), arguments.indices.contains(index + 1) else { return nil }
        return Self(rawValue: arguments[index + 1])
    }

    static var russian: Bool { Locale.preferredLanguages.first?.hasPrefix("ru") == true }

    static var shotProject: VideoProject {
        let texts = russian
            ? ["Не начинайте ролик с приветствия", "Начните с вопроса", "Который задают клиенты", "Ответьте на него одним примером", "И позовите написать вам"]
            : ["Skip the long hello", "Open with the question", "Your clients ask", "Answer it with one clear example", "Then invite them to message you"]
        let rendering = current == .shotProcessing
        return VideoProject(id: "0123456789", name: "video.mp4", state: rendering ? .rendering : .done,
                            stage: rendering ? .plan : .done, stageText: "", progress: rendering ? 55 : 100,
                            pct: rendering ? 55 : 100, error: nil, code: nil, created: "2026-12-23T12:00:00Z",
                            durationIn: 15, durationOut: rendering ? nil : 12,
                            title: russian ? "Начните с вопроса клиента" : "Open with their question", editing: false,
                            resultURL: rendering ? nil : "files/0123456789/out.mp4",
                            originalURL: "files/0123456789/in.mp4",
                            lines: texts.enumerated().map { CaptionLine(i: $0.offset, text: $0.element, start: Double($0.offset), end: Double($0.offset + 1)) },
                            options: .init(preset: .expert))
    }

    @MainActor func makeModel() -> VideosViewModel {
        if rawValue.hasPrefix("shot-") {
            let projects = self == .shotFree ? [] : [Self.shotProject]
            let model = VideosViewModel(api: MockClipsterAPIClient(projects: projects), defaults: nil)
            model.projects = projects
            model.quota = UserQuota(kind: "trial", left: 3, total: 3, maxSeconds: 120, whatsapp: "+971500000000")
            model.isLoading = false
            if self == .shotProcessing { model.activeJobID = projects.first?.id }
            model.showingKey = self == .shotFree  // quota and "invite a friend"
            return model
        }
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
        case .shotResult:
            NavigationStack(path: .constant([DebugUIScreen.shotProject])) {
                Theme.background.navigationDestination(for: VideoProject.self) { VideoDetailView(project: $0, model: model) }
            }
        case .shotStyle:
            NavigationStack {
                NewVideoView(model: model, initialMedia: selectedMedia, style: .expert, mediaSourcesEnabled: false)
            }
        case .shotProcessing:
            Theme.background.ignoresSafeArea()
                .sheet(isPresented: .constant(true)) { ProcessingSheetView(model: model) }
                .task { model.uploadThumbnail = try? await MediaInspector().inspect(SelectedMedia.preview().url).thumbnail }
        case .shotEdit:
            Theme.background.ignoresSafeArea()
                .sheet(isPresented: .constant(true)) {
                    EditVideoSheet(project: DebugUIScreen.shotProject, model: model, onApplied: {})
                }
        case .shotFree:
            VideosView(model: model)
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
