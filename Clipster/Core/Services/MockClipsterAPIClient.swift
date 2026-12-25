import Foundation

// Preview and test dependency only; no URLSession and no access to the user's Keychain.
actor MockClipsterAPIClient: ClipsterAPIClientProtocol {
    enum Scenario: Sendable { case empty, populated, failure }
    private var projects: [VideoProject]
    private let delay: Duration
    private let scenario: Scenario
    private var reads: [String: Int] = [:]
    init(_ scenario: Scenario = .populated, delay: Duration = .milliseconds(350)) {
        self.scenario = scenario
        self.delay = delay
        self.projects = scenario == .empty ? [] : Self.samples
    }
    init(projects: [VideoProject]) {
        self.scenario = .populated
        self.delay = .zero
        self.projects = projects
    }
    static let quota = UserQuota(kind: "trial", left: 1, total: 3, maxSeconds: 120, whatsapp: "+971500000000")
    static func sample(id: String = "0123456789", state: JobState = .done, stage: ProcessingStep = .done,
                       style: EditingStyle = .clean, progress: Double = 100) -> VideoProject {
        VideoProject(id: id, name: "video.mp4", state: state, stage: stage, stageText: "", progress: progress, pct: progress,
                     error: state == .error ? "Preview failure" : nil, code: state == .error ? "NO_SPEECH" : nil,
                     created: "2026-12-23T12:00:00Z", durationIn: 18, durationOut: state == .done ? 12 : nil,
                     title: nil, editing: false, resultURL: state == .done ? "files/\(id)/out.mp4" : nil,
                     originalURL: "files/\(id)/in.mp4", lines: [CaptionLine(i: 0, text: "Preview", start: 0, end: 1)],
                     options: .init(preset: style))
    }
    static var samples: [VideoProject] {
        [sample(), sample(id: "1111111111", state: .planning, stage: .plan, style: .words, progress: 55),
         sample(id: "2222222222", state: .error, stage: .error, style: .expert, progress: 10)]
    }
    private func wait() async throws {
        try await Task.sleep(for: delay)
        if scenario == .failure { throw APIError.response(status: 402, data: Data(#"{"code":"no_credits","error":"unused"}"#.utf8)) }
    }
    func ensureKey() async throws { try await wait() }
    func me() async throws -> UserQuota { try await wait(); return Self.quota }
    func usage() async throws -> Usage { try await wait(); return Usage(jobsWithUsage: 0, calls: 0, tokens: 0, costUSD: 0) }
    func verifyKey(_ key: String) async throws -> UserQuota {
        try await wait()
        if key.isEmpty { throw APIError.local("api.auth") }
        return Self.quota
    }
    static let inviteStatus = InviteStatus(code: "K7M2QX", invited: 1, max: 5, bonus: 3,
                                           url: URL(string: "https://apps.apple.com/app/id6846178685")!, canRedeem: true, pending: false)
    func invite() async throws -> InviteStatus { try await wait(); return Self.inviteStatus }
    func redeemInvite(_ code: String) async throws -> InviteStatus { try await wait(); return Self.inviteStatus }
    func jobs() async throws -> [VideoProject] { try await wait(); return projects }
    func job(_ id: String) async throws -> VideoProject {
        try await wait()
        guard let project = projects.first(where: { $0.id == id }) else { throw APIError.local("api.notfound") }
        guard !project.state.terminal else { return project }
        reads[id, default: 0] += 1
        let finished = reads[id, default: 0] >= 3
        let next = Self.sample(id: id, state: finished ? .done : .rendering,
                               stage: finished ? .done : .render, style: project.style, progress: finished ? 100 : 75)
        projects = projects.map { $0.id == id ? next : $0 }
        return next
    }
    func retry(_ id: String) async throws -> VideoProject {
        try await wait()
        let next = Self.sample(id: id, state: .queued, stage: .queue, style: projects.first { $0.id == id }?.style ?? .clean, progress: 0)
        reads[id] = 0
        projects = projects.map { $0.id == id ? next : $0 }
        return next
    }
    func edit(_ id: String, body: EditBody) async throws -> VideoProject { _ = try body.validated(); return try await retry(id) }
    func upload(file: URL, style: EditingStyle, progress: @escaping UploadProgress) async throws -> String {
        for value in [0.1, 0.4, 0.8, 1.0] { try await wait(); await progress(value) }
        let id = String(UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(10))
        projects.insert(Self.sample(id: id, state: .queued, stage: .queue, style: style, progress: 0), at: 0)
        return id
    }
    func download(path: String) async throws -> URL {
        guard let url = Bundle.main.url(forResource: "PreviewClip", withExtension: "mp4") else { throw APIError.local("api.notReady") }
        return url
    }
    func pendingUploads() async -> Int { 0 }
    func recoveredUploadErrors() async -> [APIError] { [] }
}

extension SelectedMedia {
    static func preview(duration: Double = 12) -> Self {
        let url = Bundle.main.url(forResource: "PreviewClip", withExtension: "mp4") ?? URL(fileURLWithPath: "/preview-unavailable.mp4")
        return Self(url: url, duration: duration, bytes: 23_000_000, thumbnail: nil)
    }
}
