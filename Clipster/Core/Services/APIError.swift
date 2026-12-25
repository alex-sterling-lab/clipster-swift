import Foundation

struct APIError: Error, LocalizedError, Sendable, Equatable {
    let status: Int
    let code: String?
    let localizationKey: String
    let serverText: String?

    static let knownCodes: Set<String> = [
        "AUTH_REQUIRED", "DEVICE_INVALID", "TRIAL_LIMIT", "no_credits", "FILE_REQUIRED",
        "OPTIONS_INVALID", "DISK_LOW", "DAILY_LIMIT", "VIDEO_INVALID", "VIDEO_TOO_LONG",
        "RETRY_STATE", "SOURCE_GONE", "RETRY_LIMIT", "EDIT_STATE", "EDIT_SOURCE_GONE",
        "BODY_INVALID", "TITLE_INVALID", "LINES_INVALID", "LINE_INVALID", "LINE_TEXT_INVALID",
        "EDIT_EMPTY", "INVITE_UNKNOWN", "INVITE_OWN", "INVITE_NOT_NEW", "INVITE_FULL", "TIMEOUT", "DISK_FULL", "NO_SPEECH", "LLM_UNAVAILABLE", "PLAN_FAILED",
        "AUDIO_INVALID", "ADMIN_VIDEO_TOO_LONG", "LINE_NOT_FOUND", "INTERNAL_ERROR", "EDIT_FAILED", "UNKNOWN_ERROR"
    ]
    static func local(_ key: String) -> Self {
        Self(status: 0, code: nil, localizationKey: key, serverText: nil)
    }
    static func response(status: Int, data: Data) -> Self {
        struct Payload: Decodable { let error: String?; let code: String? }
        let payload = try? JSONDecoder().decode(Payload.self, from: data)
        if let code = payload?.code, knownCodes.contains(code) {
            return Self(status: status, code: code, localizationKey: "errorCode.\(code)", serverText: payload?.error)
        }
        let key = switch status {
        case 401: "api.auth"
        case 402: "api.credits"
        case 404: "api.notfound"
        case 409: "api.conflict"
        case 410: "api.gone"
        case 413: "ui.tooLong"
        case 429: "api.limit"
        case 507: "api.disk"
        case 400: "api.bad"
        default: "api.server"
        }
        return Self(status: status, code: payload?.code, localizationKey: key, serverText: payload?.error)
    }
    func message(language: AppLanguage = .current) -> String { L10n.text(localizationKey, language: language) }
    var errorDescription: String? { message() }
}

enum APIResponse {
    static func decode<T: Decodable>(_ type: T.Type, data: Data, status: Int) throws -> T {
        guard (200..<300).contains(status) else { throw APIError.response(status: status, data: data) }
        do { return try JSONDecoder().decode(type, from: data) }
        catch { throw APIError.local("ui.invalidResponse") }
    }
}
