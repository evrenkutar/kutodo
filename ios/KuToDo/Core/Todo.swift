import Foundation
struct Todo: Identifiable, Codable, Equatable, Sendable {
    let id: ItemID
    let title: String
    var done = false
    var starred = false
    var assignee: String?
    var dueDate: String?
    var note = ""
    // Only top-level tasks include the subtasks field on the wire.
    var subtasks: [Todo]?

    var steps: [Todo] { subtasks ?? [] }
    var stepIDs: [ItemID] { steps.map(\.id) }

    private enum CodingKeys: String, CodingKey {
        case id, title, done, starred, assignee, note, subtasks
        case dueDate = "due_date"
    }

    static func dayFormat(in zone: TimeZone = .current) -> Date.ISO8601FormatStyle {
        Date.ISO8601FormatStyle(timeZone: zone).year().month().day()
    }

    var dueDay: Date? {
        guard let dueDate else { return nil }
        return try? Self.dayFormat().parse(dueDate)
    }

    func isOverdue(at now: Date, in zone: TimeZone = .current) -> Bool {
        guard !done, let dueDate else { return false }
        return dueDate < Self.dayFormat(in: zone).format(now)
    }
}
