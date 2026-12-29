struct User: Codable, Sendable {
    let id: Int
    let username: String
    let expires: Double
    var picture: String
}
