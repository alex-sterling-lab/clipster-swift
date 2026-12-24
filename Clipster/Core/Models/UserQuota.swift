import Foundation

struct Usage: Codable, Sendable {
    let jobsWithUsage: Int
    let calls: Int
    let tokens: Int
    let costUSD: Double
    enum CodingKeys: String, CodingKey {
        case calls, tokens
        case jobsWithUsage = "jobs_with_usage"
        case costUSD = "cost_usd"
    }
}

struct UserQuota: Codable, Equatable, Sendable {
    let kind: String
    let left: Int?
    let total: Int?
    let maxSeconds: Int
    let whatsapp: String?
    enum CodingKeys: String, CodingKey {
        case kind, left, total, whatsapp
        case maxSeconds = "max_sec"
    }
    var exhausted: Bool { left == 0 }
    // Product limit remains two minutes even for an admin key with max_sec = 180.
    var clipLimit: Double { Double(min(120, max(1, maxSeconds))) }
    var fraction: Double {
        guard let left, let total, total > 0 else { return 1 }
        return min(1, max(0, Double(left) / Double(total)))
    }
    var label: String {
        guard let left, let total else { return L10n.text("usage.unlimited") }
        return L10n.text("usage.remaining", ["left": "\(left)", "total": "\(total)"])
    }
}
