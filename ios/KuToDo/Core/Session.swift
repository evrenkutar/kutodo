import Foundation

struct Session: Codable, Sendable {
    let token: String
    var user: User

    var expired: Bool { user.expires <= Date.now.timeIntervalSince1970 }
}
