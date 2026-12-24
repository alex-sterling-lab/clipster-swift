import Foundation

actor ProjectMediaStore {
    private let api: any ClipsterAPIClientProtocol
    private struct Download { let id: UUID; let task: Task<URL, any Error> }
    private var downloads: [String: Download] = [:]
    private var downloadTail: Task<Void, Never>?
    init(api: any ClipsterAPIClientProtocol) { self.api = api }
    func file(path: String) async throws -> URL {
        if let entry = downloads[path] { return try await entry.task.value }
        let id = UUID()
        let previous = downloadTail
        let task = Task {
            // Avoid downloading several full results at once while a grid is scrolling.
            await previous?.value
            try Task.checkCancellation()
            return try await api.download(path: path)
        }
        downloadTail = Task { _ = try? await task.value }
        downloads[path] = Download(id: id, task: task)
        do { return try await task.value }
        catch {
            if downloads[path]?.id == id { downloads[path] = nil }
            throw error
        }
    }
    func invalidate(_ project: VideoProject) {
        if let path = project.resultURL {
            downloads[path]?.task.cancel()
            downloads[path] = nil
        }
        if let folder = try? MediaFiles.directory("Thumbnails") {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(project.id).appendingPathExtension("jpg"))
        }
    }
    func saveThumbnail(_ data: Data?, id: String) {
        guard let data, let folder = try? MediaFiles.directory("Thumbnails") else { return }
        try? data.write(to: folder.appendingPathComponent(id).appendingPathExtension("jpg"), options: .atomic)
    }
    func thumbnail(_ project: VideoProject) async -> Data? {
        guard let folder = try? MediaFiles.directory("Thumbnails") else { return nil }
        let path = folder.appendingPathComponent(project.id).appendingPathExtension("jpg")
        if let data = try? Data(contentsOf: path) { return data }
        // The API has no thumbnail endpoint. Fetch authenticated results only for visible finished cards.
        guard project.state == .done, let result = project.resultURL,
              let local = try? await file(path: result),
              let media = try? await MediaInspector().inspect(local), !Task.isCancelled else { return nil }
        saveThumbnail(media.thumbnail, id: project.id)
        return media.thumbnail
    }
}
