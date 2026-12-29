struct TodoList: Identifiable, Codable, Equatable, Sendable {
    let id: Int
    let name: String
    let icon: String
    let shared: Bool
    let starred: Bool
}
