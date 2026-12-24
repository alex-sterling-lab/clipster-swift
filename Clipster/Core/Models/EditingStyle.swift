import Foundation

enum EditingStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case clean, words, expert
    var id: String { rawValue }
    var title: String { L10n.text("pick.presets.\(rawValue).label") }
    var hint: String { L10n.text("ui.style.\(rawValue)") }
    var symbol: String {
        switch self {
        case .clean: "captions.bubble.fill"
        case .words: "textformat.size"
        case .expert: "sparkles"
        }
    }
}
