import Foundation

typealias UploadProgress = @MainActor @Sendable (Double) -> Void

protocol ClipsterAPIClientProtocol: Sendable {
    func ensureKey() async throws
    func me() async throws -> UserQuota
    func usage() async throws -> Usage
    func verifyKey(_ key: String) async throws -> UserQuota
    func invite() async throws -> InviteStatus
    func redeemInvite(_ code: String) async throws -> InviteStatus
    func jobs() async throws -> [VideoProject]
    func job(_ id: String) async throws -> VideoProject
    func retry(_ id: String) async throws -> VideoProject
    func edit(_ id: String, body: EditBody) async throws -> VideoProject
    func upload(file: URL, style: EditingStyle, progress: @escaping UploadProgress) async throws -> String
    func download(path: String) async throws -> URL
    func pendingUploads() async -> Int
    func recoveredUploadErrors() async -> [APIError]
}

struct RequestFactory: Sendable {
    static let baseURL = URL(string: "https://sterling.company/montage/")!
    let language: AppLanguage

    func make(_ path: String, method: String = "GET", token: String?, body: Data? = nil) throws -> URLRequest {
        guard !path.hasPrefix("/"), !path.contains(".."), !path.contains(":"), !path.contains("?"), !path.contains("#"),
              let url = URL(string: path, relativeTo: Self.baseURL)?.absoluteURL,
              url.scheme == "https", url.host == Self.baseURL.host, url.port == Self.baseURL.port,
              url.standardized.path.hasPrefix(Self.baseURL.path) else {
            throw APIError.local("ui.invalidResponse")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(token, forHTTPHeaderField: "X-Token")
        request.setValue(language.rawValue, forHTTPHeaderField: "X-App-Lang")
        request.httpBody = body
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        request.timeoutInterval = 60
        return request
    }
}

protocol HTTPTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, Int)
    func download(for request: URLRequest) async throws -> (URL, Int)
}

struct URLSessionTransport: HTTPTransport {
    let session: URLSession
    init() {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        session = URLSession(configuration: config, delegate: SameOriginDelegate(), delegateQueue: nil)
    }
    func data(for request: URLRequest) async throws -> (Data, Int) {
        let (data, response) = try await session.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
    func download(for request: URLRequest) async throws -> (URL, Int) {
        let (url, response) = try await session.download(for: request)
        return (url, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}

actor ClipsterAPIClient: ClipsterAPIClientProtocol {
    private let credentials: CredentialStore
    private let transport: any HTTPTransport
    private let factory: RequestFactory
    private let uploads: BackgroundUploader
    private var bootstrap: Task<Void, Error>?
    private var credentialRevision = 0

    init(credentials: CredentialStore, language: AppLanguage = .current,
         transport: any HTTPTransport = URLSessionTransport(), uploads: BackgroundUploader = .shared) {
        self.credentials = credentials
        self.factory = RequestFactory(language: language)
        self.transport = transport
        self.uploads = uploads
    }

    func ensureKey() async throws {
        if try await credentials.token() != nil { return }
        if let bootstrap { return try await bootstrap.value }
        let task = Task { try await self.createTrial() }
        bootstrap = task
        defer { bootstrap = nil }
        try await task.value
    }
    private func createTrial() async throws {
        struct Trial: Decodable, Sendable { let key: String }
        let revision = credentialRevision
        let device = try await credentials.deviceID()
        let body = try JSONEncoder().encode(["device": device])
        let request = try factory.make("api/trial", method: "POST", token: nil, body: body)
        let value: Trial = try await send(request)
        guard !value.key.isEmpty else { throw APIError.local("api.missingKey") }
        // A trial response must never overwrite a key the user activated while it was in flight.
        if credentialRevision == revision { try await credentials.saveToken(value.key) }
    }
    private func authorized(_ path: String, method: String = "GET", body: Data? = nil) async throws -> URLRequest {
        guard let token = try await credentials.token(), !token.isEmpty else { throw APIError.local("api.auth") }
        return try factory.make(path, method: method, token: token, body: body)
    }
    private func send<T: Decodable & Sendable>(_ request: URLRequest) async throws -> T {
        for attempt in 0..<3 {
            do {
                let (data, status) = try await transport.data(for: request)
                return try APIResponse.decode(T.self, data: data, status: status)
            } catch let error as APIError { throw error }
            catch is CancellationError { throw CancellationError() }
            catch {
                if Task.isCancelled { throw CancellationError() }
                guard request.httpMethod == "GET", attempt < 2 else { throw APIError.local("api.network") }
                try await Task.sleep(for: .milliseconds(600 * (attempt + 1)))
            }
        }
        throw APIError.local("api.network")
    }
    func me() async throws -> UserQuota {
        let request = try await authorized("api/me")
        return try await send(request)
    }
    func usage() async throws -> Usage {
        let request = try await authorized("api/usage")
        return try await send(request)
    }
    func verifyKey(_ input: String) async throws -> UserQuota {
        credentialRevision += 1
        let key = CredentialStore.normalize(input)
        guard !key.isEmpty else { throw APIError.local("api.auth") }
        let request = try factory.make("api/me", token: key)
        let quota: UserQuota = try await send(request)
        credentialRevision += 1
        try await credentials.saveToken(key)
        return quota
    }
    func invite() async throws -> InviteStatus {
        let request = try await authorized("api/invite")
        return try await send(request)
    }
    func redeemInvite(_ code: String) async throws -> InviteStatus {
        let body = try JSONEncoder().encode(["code": code])
        let request = try await authorized("api/invite", method: "POST", body: body)
        return try await send(request)
    }
    func jobs() async throws -> [VideoProject] {
        struct Response: Decodable, Sendable { let jobs: [VideoProject] }
        let request = try await authorized("api/jobs")
        let response: Response = try await send(request)
        return response.jobs
    }
    func job(_ id: String) async throws -> VideoProject {
        let request = try await authorized("api/jobs/\(try validID(id))")
        return try await send(request)
    }
    func retry(_ id: String) async throws -> VideoProject {
        let request = try await authorized("api/jobs/\(try validID(id))/retry", method: "POST")
        return try await send(request)
    }
    func edit(_ id: String, body: EditBody) async throws -> VideoProject {
        let body = try JSONEncoder().encode(body.validated())
        let request = try await authorized("api/jobs/\(try validID(id))/edit", method: "POST", body: body)
        return try await send(request)
    }
    private func validID(_ id: String) throws -> String {
        guard id.range(of: "^[0-9a-f]{10}$", options: .regularExpression) != nil else { throw APIError.local("api.notfound") }
        return id
    }
    func upload(file: URL, style: EditingStyle, progress: @escaping UploadProgress) async throws -> String {
        let request = try await authorized("api/jobs", method: "POST")
        let multipart = try await Task.detached(priority: .utility) { try MultipartFile.create(video: file, style: style) }.value
        return try await uploads.upload(request: request, multipart: multipart, progress: progress)
    }
    func pendingUploads() async -> Int { await uploads.pendingCount() }
    func recoveredUploadErrors() async -> [APIError] { uploads.takeRecoveredErrors() }
    func download(path: String) async throws -> URL {
        let request = try await authorized(path)
        do {
            let (temporary, status) = try await transport.download(for: request)
            guard status == 200 else {
                let data = (try? Data(contentsOf: temporary)) ?? Data()
                try? FileManager.default.removeItem(at: temporary)
                throw APIError.response(status: status, data: data)
            }
            let folder = try MediaFiles.directory("Downloads")
            let target = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
            try FileManager.default.moveItem(at: temporary, to: target)
            return target
        } catch let error as APIError { throw error }
        catch is CancellationError { throw CancellationError() }
        catch {
            if Task.isCancelled { throw CancellationError() }
            throw APIError.local("api.network")
        }
    }
}
