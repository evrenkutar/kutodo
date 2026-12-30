import Foundation
import UserNotifications

@MainActor
final class ReminderNotifications: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderNotifications()
    private let center = UNUserNotificationCenter.current()
    private weak var store: Store?
    private var update: Task<Void, Never>?

    func install(_ store: Store) {
        self.store = store
        center.delegate = self
        let snooze = UNNotificationAction(identifier: "snooze", title: "Snooze 10 minutes", options: .foreground)
        center.setNotificationCategories([
            UNNotificationCategory(identifier: "due", actions: [snooze], intentIdentifiers: [])
        ])
        store.remindersChanged = { self.refresh() }
        refresh()
    }

    func authorize() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .sound])
    }

    // Serialize updates so an in-flight add can't outlive a deletion or sign-out.
    func refresh() {
        let previous = update
        previous?.cancel()
        update = Task {
            await previous?.value
            guard !Task.isCancelled, let store else { return }
            let reminders = store.account?.session.expired == false ? store.data.reminders ?? [] : []
            let valid = Set(reminders.map(\.id))
            let pending = await center.pendingNotificationRequests().filter { $0.content.categoryIdentifier == "due" }
            let delivered = await center.deliveredNotifications().map(\.request).filter { $0.content.categoryIdentifier == "due" }
            guard !Task.isCancelled else { return }
            let scheduled = Set(pending.map(\.identifier))
            center.removePendingNotificationRequests(withIdentifiers: Array(scheduled.subtracting(valid)))
            center.removeDeliveredNotifications(withIdentifiers: delivered.map(\.identifier).filter { !valid.contains($0) })
            for reminder in reminders where !scheduled.contains(reminder.id) {
                guard !Task.isCancelled else { return }
                guard let date = reminder.fireDate(), date > .now else { continue }
                let content = UNMutableNotificationContent()
                content.title = "KuToDo reminder"
                content.body = reminder.title
                content.sound = .default
                content.categoryIdentifier = "due"
                var calendar = Calendar(identifier: .gregorian)
                if reminder.snoozedUntil != nil { calendar.timeZone = .gmt }
                var parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
                parts.calendar = calendar
                if reminder.snoozedUntil != nil { parts.timeZone = .gmt }
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                do {
                    try await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
                } catch {
                    if !Task.isCancelled { store.message = "Could not schedule reminder: \(error.localizedDescription)" }
                }
            }
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == "snooze" else { return }
        let id = response.notification.request.identifier
        await snooze(id)
    }

    private func snooze(_ id: String) async {
        store?.snooze(id)
        await update?.value
    }
}
