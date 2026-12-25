import Foundation

struct InviteStatus: Codable, Equatable, Sendable {
    let code: String
    let invited: Int
    let max: Int
    let bonus: Int
    let url: URL
    let canRedeem: Bool
    let pending: Bool
    enum CodingKeys: String, CodingKey {
        case code, invited, max, bonus, url, pending
        case canRedeem = "can_redeem"
    }
}
