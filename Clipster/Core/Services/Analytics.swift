import Foundation

enum VideoSource: String, Sendable { case photos, camera }

/// The closed set of events. No case can carry user content, file names, keys or free-form text.
enum AnalyticsEvent: Sendable {
    case appOpen
    case videoSelected(VideoSource)
    case generateTapped(EditingStyle)
    case editReady
    case editFailed(code: String?)
    case videoSaved
    case videoShared
    case limitReached
    case keySheetOpened
    case keyActivated
    case whatsappTapped
    case inviteShared
    case inviteRedeemed

    var name: String {
        switch self {
        case .appOpen: "app_open"
        case .videoSelected: "video_selected"
        case .generateTapped: "generate_tapped"
        case .editReady: "edit_ready"
        case .editFailed: "edit_failed"
        case .videoSaved: "video_saved"
        case .videoShared: "video_shared"
        case .limitReached: "limit_reached"
        case .keySheetOpened: "key_sheet_opened"
        case .keyActivated: "key_activated"
        case .whatsappTapped: "whatsapp_tapped"
        case .inviteShared: "invite_shared"
        case .inviteRedeemed: "invite_redeemed"
        }
    }

    var properties: [String: String] {
        switch self {
        case .videoSelected(let source): ["source": source.rawValue]
        case .generateTapped(let style): ["style": style.rawValue]
        case .editFailed(let code):
            // Only codes the app already knows; anything else the server says is collapsed.
            code.flatMap { $0.isEmpty ? nil : ["code": APIError.knownCodes.contains($0) ? $0 : "UNKNOWN_ERROR"] } ?? [:]
        default: [:]
        }
    }
}

/// Fire-and-forget PostHog capture. Does nothing unless a real project key was inserted at release build time.
final class Analytics: Sendable {
    typealias Send = @Sendable (URLRequest) -> Void

    static let shared = Analytics(key: "__POSTHOG_KEY__", enabled: !isAutomatedRun)
    private static let endpoint = URL(string: "https://eu.i.posthog.com/capture/")!
    private static let idKey = "analyticsInstallID"

    private let key: String
    private let installID: String?
    private let send: Send

    init(key: String, enabled: Bool = true, defaults: UserDefaults = .standard, send: @escaping Send = Analytics.post) {
        self.key = key
        self.send = send
        guard enabled, key.hasPrefix("phc_") else { installID = nil; return }
        if let saved = defaults.string(forKey: Self.idKey) { installID = saved }
        else {
            let next = UUID().uuidString
            defaults.set(next, forKey: Self.idKey)
            installID = next
        }
    }

    func track(_ event: AnalyticsEvent) {
        guard let installID else { return }
        var properties: [String: Any] = event.properties
        properties["app"] = "clipster"
        properties["app_version"] = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        properties["app_build"] = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        properties["language"] = AppLanguage.current.rawValue
        properties["$process_person_profile"] = false
        properties["$geoip_disable"] = true
        let payload: [String: Any] = [
            "api_key": key, "event": event.name, "distinct_id": installID,
            "timestamp": Date().ISO8601Format(), "properties": properties
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return }
        var request = URLRequest(url: Self.endpoint, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        send(request)
    }

    private static let session = URLSession(configuration: .ephemeral)
    static let post: Send = { request in session.dataTask(with: request).resume() }

    private static var isAutomatedRun: Bool {
        let environment = ProcessInfo.processInfo.environment
        #if DEBUG
        if DebugUIScreen.current != nil { return true }
        #endif
        return NSClassFromString("XCTestCase") != nil
            || environment["XCTestConfigurationFilePath"] != nil
            || environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }
}
