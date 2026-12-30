import Foundation
import Testing
@testable import KuToDoCore

private let list = TodoList(id: 7, name: "Home", icon: "", shared: true, starred: false)
private let alert = Reminder(list: 7, item: .key("step"), title: "Call", day: "2031-05-02", hour: 9, minute: 15)

private func workspace() -> Workspace {
    let step = Todo(id: alert.item, title: alert.title, dueDate: alert.day)
    let task = Todo(id: .number(4), title: "Plan", subtasks: [step])
    let board = Board(list: list, members: [], pictures: [:], tasks: [task], errors: [])
    return Workspace(catalog: Catalog(lists: [list]), boards: [7: board], reminders: [alert])
}

@Test func reminderFollowsLocalCalendar() throws {
    let zone = try #require(TimeZone(secondsFromGMT: 10 * 3600))
    let fire = try #require(alert.fireDate(in: zone))
    #expect(fire.ISO8601Format() == "2031-05-01T23:15:00Z")
}

@Test func snoozePersistsWithoutChangingSharedDate() throws {
    var data = workspace()
    let fire = try #require(alert.fireDate())
    data.snooze(alert.id, now: fire.addingTimeInterval(-1))
    #expect(data.reminders == [alert])
    data.snooze(alert.id, now: fire)
    let saved = try JSONEncoder().encode(data)
    var restored = try JSONDecoder().decode(Workspace.self, from: saved)
    restored.snooze(alert.id, now: fire.addingTimeInterval(900))
    let next = try #require(restored.reminder(for: alert.item, in: 7))
    #expect(next.id != alert.id)
    #expect(next.fireDate() == fire.addingTimeInterval(600))
    #expect(restored.pending.isEmpty)
    #expect(restored.board(7)?.tasks.first?.steps.first?.dueDate == alert.day)
    restored.pending.append(Edit(.dueDate(alert.item, "2031-05-03"), in: 7))
    restored.reconcileReminders()
    let moved = try #require(restored.reminders?.first)
    #expect(moved.day == "2031-05-03" && moved.snoozedUntil == nil && moved.id != next.id)
}

@Test func cancelAfterOfflineEditOrRevocation() {
    for change in [Change.done(alert.item, true), .dueDate(alert.item, nil), .delete(.number(4), steps: [alert.item])] {
        var data = workspace()
        data.pending.append(Edit(change, in: 7))
        data.reconcileReminders()
        #expect(data.reminders == [])
    }
    var data = workspace()
    data.update(Catalog())
    data.reconcileReminders()
    #expect(data.reminders == [])
}
