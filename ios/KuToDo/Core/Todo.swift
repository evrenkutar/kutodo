import Foundation
struct Todo: Identifiable, Codable, Equatable, Sendable {
    let id: ItemID
    let title: String
    var done = false
    var starred = false
    var assignee: String?
    var dueDate: String?
    var dueTime: String?
    var createdAt: Int?
    var doneAt: Int?
    var note = ""
    // Only top-level tasks include the subtasks field on the wire.
    var subtasks: [Todo]?

    var steps: [Todo] { subtasks ?? [] }
    var stepIDs: [ItemID] { steps.map(\.id) }

    private enum CodingKeys: String, CodingKey {
        case id, title, done, starred, assignee, note, subtasks
        case dueDate = "due_date"
        case dueTime = "due_time"
        case createdAt = "created_at"
        case doneAt = "done_at"
    }

    mutating func setDone(_ value: Bool, at timestamp: Int?) {
        guard done != value else { return }
        done = value
        doneAt = value ? timestamp.map { max($0, createdAt ?? 0) } : nil
    }

    static func dayFormat(in zone: TimeZone = .current) -> Date.ISO8601FormatStyle {
        Date.ISO8601FormatStyle(timeZone: zone).year().month().day()
    }

    static func clockFormat(in zone: TimeZone = .current) -> Date.VerbatimFormatStyle {
        Date.VerbatimFormatStyle(
            format: "\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)",
            locale: Locale(identifier: "en_US_POSIX"), timeZone: zone, calendar: Calendar(identifier: .gregorian)
        )
    }

    var dueClock: Date? {
        guard let dueTime else { return nil }
        return try? Self.clockFormat().parseStrategy.parse(dueTime)
    }

    mutating func setDeadline(_ value: String?) {
        let parts = value?.split(separator: "T", maxSplits: 1)
        dueDate = parts?.first.map(String.init)
        dueTime = parts?.dropFirst().first.map(String.init)
    }
    var dueDay: Date? {
        guard let dueDate else { return nil }
        return try? Self.dayFormat().parse(dueDate)
    }

    func isOverdue(at now: Date, in zone: TimeZone = .current) -> Bool {
        guard !done, let dueDate else { return false }
        let today = Self.dayFormat(in: zone).format(now)
        guard dueDate == today, let dueTime else { return dueDate < today }
        return dueTime < Self.clockFormat(in: zone).format(now)
    }
}
