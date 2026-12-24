import Foundation

enum ProcessingStep: String, Codable, CaseIterable, Sendable {
    case queue, transcribe, plan, render, done, error
    var label: String {
        let key = switch self {
        case .queue: "states.queued"
        case .transcribe: "ui.step.listen"
        case .plan: "ui.step.cut"
        case .render: "ui.step.polish"
        case .done: "states.done"
        case .error: "states.error"
        }
        return L10n.text(key)
    }
    var index: Int {
        switch self {
        case .queue: 1
        case .transcribe: 1
        case .plan: 2
        case .render: 3
        case .done: 4
        case .error: -1
        }
    }
}
