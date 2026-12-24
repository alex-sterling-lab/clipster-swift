import Foundation

enum JobState: String, Codable, Sendable {
    case queued, transcribing, planning, rendering, done, error
    var terminal: Bool { self == .done || self == .error }
}

struct CaptionLine: Codable, Identifiable, Equatable, Sendable {
    let i: Int
    var text: String
    let start: Double
    let end: Double
    var id: Int { i }
}

struct VideoProject: Codable, Identifiable, Sendable, Hashable {
    let id: String
    let name: String
    let state: JobState
    let stage: ProcessingStep
    let stageText: String
    let progress: Double
    let pct: Double
    let error: String?
    let code: String?
    let created: String
    let durationIn: Double?
    let durationOut: Double?
    let title: String?
    let editing: Bool
    let resultURL: String?
    let originalURL: String
    let lines: [CaptionLine]?
    let options: Options?

    struct Options: Codable, Sendable { let preset: EditingStyle }
    enum CodingKeys: String, CodingKey {
        case id, name, state, stage, progress, pct, error, code, created, title, editing, lines, options
        case stageText = "stage_text"
        case durationIn = "duration_in"
        case durationOut = "duration_out"
        case resultURL = "result_url"
        case originalURL = "orig_url"
    }
    var style: EditingStyle { options?.preset ?? .clean }
    var fraction: Double { min(1, max(0, progress / 100)) }
    var durationLabel: String { MediaTime.string(durationOut ?? durationIn ?? 0) }
    var displayTitle: String { title ?? L10n.text("common.video") }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

enum MediaTime {
    static func string(_ seconds: Double) -> String {
        let value = seconds.isFinite ? max(0, Int(seconds.rounded())) : 0
        return String(format: "%d:%02d", value / 60, value % 60)
    }
}

struct EditBody: Codable, Equatable, Sendable {
    var title: String?
    var lines: [Line]?
    struct Line: Codable, Equatable, Sendable { let i: Int; let text: String }

    func validated() throws -> EditBody {
        let title = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = lines?.map { Line(i: $0.i, text: $0.text.trimmingCharacters(in: .whitespacesAndNewlines)) }
        guard title != nil || !(lines ?? []).isEmpty else { throw APIError.local("api.noChanges") }
        if let title, title.isEmpty || title.unicodeScalars.count > 80 { throw APIError.local("errorCode.TITLE_INVALID") }
        for line in lines ?? [] {
            guard line.i >= 0, !line.text.isEmpty, line.text.unicodeScalars.count <= 60 else {
                throw APIError.local("errorCode.LINE_TEXT_INVALID")
            }
        }
        return EditBody(title: title, lines: lines?.isEmpty == true ? nil : lines)
    }
}
