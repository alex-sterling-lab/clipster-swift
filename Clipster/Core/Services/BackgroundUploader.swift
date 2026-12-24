import Foundation

enum MediaFiles {
    static func removeSelected(_ url: URL) {
        guard let folder = try? directory("SelectedMedia"),
              url.standardizedFileURL.deletingLastPathComponent() == folder.standardizedFileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
    static func directory(_ name: String) throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let url = base.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true,
                                               attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        var mutable = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try mutable.setResourceValues(values)
        return url
    }
}

struct MultipartFile: Sendable {
    let url: URL
    let boundary: String

    static func create(video: URL, style: EditingStyle) throws -> Self {
        let folder = try MediaFiles.directory("Uploads")
        let url = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension("multipart")
        let boundary = "Clipster-\(UUID().uuidString)"
        FileManager.default.createFile(atPath: url.path, contents: nil,
                                       attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        do {
            let output = try FileHandle(forWritingTo: url)
            defer { try? output.close() }
            let input = try FileHandle(forReadingFrom: video)
            defer { try? input.close() }
            let options = String(decoding: try JSONEncoder().encode(["preset": style.rawValue]), as: UTF8.self)
            let header = "--\(boundary)\r\nContent-Disposition: form-data; name=\"options\"\r\n\r\n\(options)\r\n" +
                "--\(boundary)\r\nContent-Disposition: form-data; name=\"video\"; filename=\"video.\(video.pathExtension.lowercased() == "mov" ? "mov" : "mp4")\"\r\nContent-Type: \(video.pathExtension.lowercased() == "mov" ? "video/quicktime" : "video/mp4")\r\n\r\n"
            try output.write(contentsOf: Data(header.utf8))
            while let chunk = try input.read(upToCount: 1024 * 1024), !chunk.isEmpty { try output.write(contentsOf: chunk) }
            try output.write(contentsOf: Data("\r\n--\(boundary)--\r\n".utf8))
            return Self(url: url, boundary: boundary)
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }
}

@MainActor
final class BackgroundEvents {
    static let shared = BackgroundEvents()
    private var completion: (() -> Void)?
    func register(_ callback: @escaping () -> Void) {
        completion = callback
    }
    func finish() {
        let callback = completion
        completion = nil
        callback?()
    }
}

// URLSession invokes delegate methods off the main actor. All mutable storage, including
// lazy session creation, is guarded by lock. No UI/Observation state crosses this boundary.
final class BackgroundUploader: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    static let identifier = "company.sterling.automontage.uploads.v1"
    static let shared = BackgroundUploader()
    private let lock = NSLock()
    private var storedSession: URLSession?
    private struct Pending: Sendable {
        let continuation: CheckedContinuation<String, any Error>
        let progress: UploadProgress
    }
    private var pending: [Int: Pending] = [:]

    private func session() -> URLSession {
        lock.withLock {
            if let storedSession { return storedSession }
            let configuration = URLSessionConfiguration.background(withIdentifier: Self.identifier)
            configuration.sessionSendsLaunchEvents = true
            configuration.isDiscretionary = false
            configuration.waitsForConnectivity = true
            configuration.timeoutIntervalForResource = 24 * 60 * 60
            configuration.httpShouldSetCookies = false
            configuration.urlCache = nil
            let queue = OperationQueue()
            queue.maxConcurrentOperationCount = 1
            let session = URLSession(configuration: configuration, delegate: self, delegateQueue: queue)
            storedSession = session
            return session
        }
    }
    func reconnect() { _ = session() }
    func pendingCount() async -> Int {
        let tasks = await session().allTasks
        return tasks.filter { $0.state == .running || $0.state == .suspended }.count
    }
    func upload(request: URLRequest, multipart: MultipartFile, progress: @escaping UploadProgress) async throws -> String {
        var request = request
        request.setValue("multipart/form-data; boundary=\(multipart.boundary)", forHTTPHeaderField: "Content-Type")
        // Only file-based tasks survive suspension. The body stays in Application Support until completion.
        return try await withCheckedThrowingContinuation { continuation in
            let task = session().uploadTask(with: request, fromFile: multipart.url)
            task.taskDescription = multipart.url.lastPathComponent
            lock.withLock { pending[task.taskIdentifier] = Pending(continuation: continuation, progress: progress) }
            task.resume()
        }
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64,
                    totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        guard totalBytesExpectedToSend > 0 else { return }
        let callback = lock.withLock { pending[task.taskIdentifier]?.progress }
        let value = min(1, Double(totalBytesSent) / Double(totalBytesExpectedToSend))
        if let callback { Task { @MainActor in callback(value) } }
    }
    private func bodyURL(_ task: URLSessionTask) -> URL? {
        guard let name = task.taskDescription, name == (name as NSString).lastPathComponent,
              name.hasSuffix(".multipart"), let folder = try? MediaFiles.directory("Uploads") else { return nil }
        return folder.appendingPathComponent(name)
    }
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let url = bodyURL(dataTask)?.appendingPathExtension("response") else { return }
        // Serial delegate queue protects disk append order; responses are persisted for relaunch recovery.
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil,
                                           attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        }
        do {
            let file = try FileHandle(forWritingTo: url)
            defer { try? file.close() }
            try file.seekToEnd()
            try file.write(contentsOf: data)
        } catch {
            dataTask.cancel() // Completion reports a recoverable upload error rather than accepting corrupt JSON.
        }
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        struct Created: Decodable { let id: String }
        let body = bodyURL(task)
        let response = body?.appendingPathExtension("response")
        let data = response.flatMap { try? Data(contentsOf: $0) } ?? Data()
        let status = (task.response as? HTTPURLResponse)?.statusCode ?? 0
        let result: Result<String, APIError>
        if error != nil { result = .failure(.local("api.uploadInterrupted")) }
        else {
            do {
                let job = try APIResponse.decode(Created.self, data: data, status: status)
                guard !job.id.isEmpty else { throw APIError.local("api.missingId") }
                result = .success(job.id)
            } catch let failure as APIError { result = .failure(failure) }
            catch { result = .failure(.local("ui.invalidResponse")) }
        }
        let saved = lock.withLock { pending.removeValue(forKey: task.taskIdentifier) }
        if let saved {
            switch result {
            case .success(let id):
                Task { @MainActor in saved.progress(1) }
                saved.continuation.resume(returning: id)
            case .failure(let failure): saved.continuation.resume(throwing: failure)
            }
        } else if case .failure(let failure) = result, let body {
            // No continuation after process relaunch. Surface the error on next refresh, without secrets.
            let record = ["status": "\(failure.status)", "key": failure.localizationKey, "code": failure.code ?? ""]
            if let data = try? JSONEncoder().encode(record) {
                lock.withLock { try? data.write(to: body.appendingPathExtension("failure"), options: .atomic) }
            }
        }
        if let body { try? FileManager.default.removeItem(at: body) }
        if let response { try? FileManager.default.removeItem(at: response) }
    }
    func takeRecoveredErrors() -> [APIError] {
        lock.withLock {
            guard let folder = try? MediaFiles.directory("Uploads"),
                  let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return [] }
            return files.filter { $0.pathExtension == "failure" }.compactMap { url in
                defer { try? FileManager.default.removeItem(at: url) }
                guard let data = try? Data(contentsOf: url), let record = try? JSONDecoder().decode([String: String].self, from: data),
                      let key = record["key"] else { return nil }
                return APIError(status: Int(record["status"] ?? "0") ?? 0, code: record["code"], localizationKey: key, serverText: nil)
            }
        }
    }
    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        Task { @MainActor in BackgroundEvents.shared.finish() }
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(SameOriginDelegate.redirect(request, original: task.originalRequest))
    }
}
