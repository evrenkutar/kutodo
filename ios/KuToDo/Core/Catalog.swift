struct Catalog: Codable, Equatable, Sendable {
    var lists: [TodoList] = []
    var icons: [String] = []
}
