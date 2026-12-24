import Foundation
import Observation

@MainActor
@Observable
final class VideosViewModel {
    let api: any ClipsterAPIClientProtocol
    let mediaStore: ProjectMediaStore
    var projects: [VideoProject] = []
    var quota: UserQuota?
    var isLoading = true
    var error: String?
    var uploadError: String?
    var showingKey = false
    var uploading = false
    var uploadProgress = 0.0
    var uploadThumbnail: Data?
    var activeJobID: String?
    var restoredUploads = 0
    var successCount = 0
    private var hidden: Set<String>
    private var refreshing = false
    private var revision = 0
    private var uploadTask: Task<Void, Never>?
    private let defaults: UserDefaults?
    var visibleProjects: [VideoProject] { projects.filter { !hidden.contains($0.id) } }
    var busyUploads: Bool { uploading || restoredUploads > 0 }
    var activeProject: VideoProject? { projects.first { $0.id == activeJobID } }

    init(api: any ClipsterAPIClientProtocol, defaults: UserDefaults? = .standard) {
        self.api = api
        self.mediaStore = ProjectMediaStore(api: api)
        self.defaults = defaults
        self.hidden = Set(defaults?.stringArray(forKey: "hiddenProjects") ?? [])
    }
    func run() async {
        await refresh()
        while !Task.isCancelled {
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            await refresh()
        }
    }
    func refresh() async {
        guard !refreshing else { return }
        refreshing = true
        let currentRevision = revision
        defer { refreshing = false; isLoading = false }
        do {
            try await api.ensureKey()
            async let fetchedQuota = api.me()
            let fetchedProjects = try await api.jobs()
            let nextQuota = try await fetchedQuota
            guard currentRevision == revision, !Task.isCancelled else { return }
            let finished = fetchedProjects.filter { next in
                next.state == .done && projects.contains { $0.id == next.id && !$0.state.terminal }
            }.count
            projects = fetchedProjects
            quota = nextQuota
            successCount += finished
            restoredUploads = await api.pendingUploads()
            let failures = await api.recoveredUploadErrors()
            if let failure = failures.first { uploadError = failure.localizedDescription }
            error = nil
        } catch is CancellationError { }
        catch { self.error = error.localizedDescription }
    }
    func activate(_ input: String) async throws {
        guard !busyUploads else { throw APIError.local("ui.waitUpload") }
        let result = try await api.verifyKey(input)
        revision += 1
        projects = []
        quota = result
        activeJobID = nil
        uploadError = nil
        await refresh()
    }
    func generate(media: SelectedMedia, style: EditingStyle) {
        guard !busyUploads else { return }
        guard quota?.exhausted != true else { showingKey = true; return }
        guard media.duration <= (quota?.clipLimit ?? 120) else { error = L10n.text("ui.tooLong"); return }
        uploading = true
        uploadProgress = 0
        uploadThumbnail = media.thumbnail
        activeJobID = nil
        error = nil
        uploadError = nil
        // Owned by the model, not the presented sheet. Dismissing it never cancels the upload.
        uploadTask = Task { [self] in
            defer { uploading = false; uploadTask = nil }
            do {
                let id = try await api.upload(file: media.url, style: style) { [weak self] value in
                    self?.uploadProgress = value
                }
                activeJobID = id
                await mediaStore.saveThumbnail(media.thumbnail, id: id)
                // Multipart already contains the bytes; release our copied input after acceptance.
                MediaFiles.removeSelected(media.url)
                successCount += 1
                await refresh()
            } catch { self.uploadError = error.localizedDescription }
        }
    }
    func retry(_ project: VideoProject) async {
        do {
            let next = try await api.retry(project.id)
            upsert(next)
        } catch { self.error = error.localizedDescription }
    }
    func applyEdit(_ project: VideoProject, body: EditBody) async throws {
        let next = try await api.edit(project.id, body: body)
        await mediaStore.invalidate(project)
        upsert(next)
    }
    func upsert(_ project: VideoProject) {
        if let index = projects.firstIndex(where: { $0.id == project.id }) { projects[index] = project }
        else { projects.insert(project, at: 0) }
    }
    func hide(_ project: VideoProject) {
        hidden.insert(project.id)
        defaults?.set(Array(hidden), forKey: "hiddenProjects")
    }
    static func preview(loading: Bool = false, empty: Bool = false, failed: Bool = false) -> VideosViewModel {
        let model = VideosViewModel(api: MockClipsterAPIClient(empty ? .empty : .populated), defaults: nil)
        model.projects = empty ? [] : MockClipsterAPIClient.samples
        model.quota = MockClipsterAPIClient.quota
        model.isLoading = loading
        if failed { model.error = L10n.text("api.network") }
        return model
    }
}
