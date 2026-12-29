import Foundation

struct Account: Codable, Sendable {
    let origin: URL
    var session: Session
    var api: API { API(origin: origin, token: session.token) }
}
