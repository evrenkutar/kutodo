import Foundation

struct Reminder: Codable, Equatable, Sendable {
    // Rotate the notification identifier whenever a reminder is replaced.
    var id = UUID().uuidString
    let list: Int
    let item: ItemID
    let title: String
    var day: String
    let hour: Int
    let minute: Int
    var snoozedUntil: Date?

    func fireDate(in zone: TimeZone = .current) -> Date? {
        if let snoozedUntil { return snoozedUntil }
        guard let date = try? Todo.dayFormat(in: zone).parse(day) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date)
    }
}

extension Workspace {
    func reminder(for item: ItemID, in list: Int) -> Reminder? {
        reminders?.first { $0.list == list && $0.item == item }
    }

    mutating func setReminder(_ reminder: Reminder?, for item: ItemID, in list: Int) {
        reminders?.removeAll { $0.list == list && $0.item == item }
        if let reminder {
            if reminders == nil { reminders = [] }
            reminders?.append(reminder)
        }
    }

    mutating func snooze(_ id: String, now: Date = .now) {
        guard var reminder = reminders?.first(where: { $0.id == id }),
              let fire = reminder.fireDate(), fire <= now else { return }
        reminder.id = UUID().uuidString
        reminder.snoozedUntil = Date(timeIntervalSince1970: ceil(now.timeIntervalSince1970) + 10 * 60)
        setReminder(reminder, for: reminder.item, in: reminder.list)
    }

    // Reconcile against the same optimistic snapshots displayed by the UI.
    mutating func reconcileReminders() {
        guard let saved = reminders, !saved.isEmpty else { return }
        var result: [Reminder] = []
        for (list, entries) in Dictionary(grouping: saved, by: \.list) {
            guard catalog.lists.contains(where: { $0.id == list }), let board = board(list) else { continue }
            var days: [ItemID: String] = [:]
            for task in board.tasks {
                if !task.done { days[task.id] = task.dueDate }
                for step in task.steps where !step.done { days[step.id] = step.dueDate }
            }
            for var entry in entries {
                guard let day = days[entry.item] else { continue }
                if day != entry.day {
                    entry.id = UUID().uuidString
                    entry.day = day
                    entry.snoozedUntil = nil
                }
                result.append(entry)
            }
        }
        reminders = result.sorted { $0.id < $1.id }
    }
}
