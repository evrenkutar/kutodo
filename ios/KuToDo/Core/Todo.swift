struct Todo: Identifiable, Codable, Equatable, Sendable {
    let id: ItemID
    let title: String
    var done = false
    var starred = false
    var assignee: String?
    var note = ""
    // Only top-level tasks include the subtasks field on the wire.
    var subtasks: [Todo]?

    var steps: [Todo] { subtasks ?? [] }
    var stepIDs: [ItemID] { steps.map(\.id) }
}
