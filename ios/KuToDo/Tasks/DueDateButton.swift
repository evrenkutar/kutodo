import SwiftUI

struct DueDateLabel: View {
    let task: Todo

    var body: some View {
        if task.dueDate != nil {
            TimelineView(.everyMinute) { context in
                if let day = task.dueDay {
                    let overdue = task.isOverdue(at: context.date)
                    let date = day.formatted(date: .abbreviated, time: .omitted)
                    let time = task.dueClock.map { $0.formatted(date: .omitted, time: .shortened) }
                    let deadline = time.map { "\(date) · \($0)" } ?? date
                    Label(overdue ? "Overdue · \(deadline)" : "Due \(deadline)", systemImage: "calendar")
                        .nunito(.caption1, weight: overdue ? 600 : 400)
                        .foregroundStyle(overdue ? Color.red : Color.secondary)
                }
            }
        }
    }
}

struct DueDateButton: View {
    let task: Todo
    let list: Int
    @Environment(Store.self) private var store
    @State private var editing = false
    @State private var selection = Date.now
    @State private var timed = false
    @State private var dueTime = Date.now
    @State private var enabled = false
    @State private var time = Date.now
    @State private var saving = false
    @State private var problem: String?

    private var reminder: Reminder? { store.data.reminder(for: task.id, in: list) }

    var body: some View {
        Button {
            selection = task.dueDay ?? .now
            timed = task.dueTime != nil
            dueTime = task.dueClock ?? .now
            enabled = reminder != nil
            time = reminder?.fireDate() ?? Date.now.addingTimeInterval(3600)
            problem = nil
            editing = true
        } label: {
            if task.dueDate == nil {
                Label("Set due date", systemImage: "calendar.badge.plus")
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    DueDateLabel(task: task)
                    if let fire = reminder?.fireDate() {
                        Label(fire.formatted(date: .abbreviated, time: .shortened), systemImage: "bell.fill")
                            .nunito(.caption1)
                    }
                }
            }
        }
        .buttonStyle(.borderless)
        .accessibilityHint(task.title)
        .sheet(isPresented: $editing) {
            NavigationStack {
                Form {
                    Section(task.title) {
                        DatePicker("Due date", selection: $selection, displayedComponents: .date)
                            .datePickerStyle(.graphical)
                        Toggle("Include time", isOn: $timed)
                        if timed {
                            DatePicker("Due time", selection: $dueTime, displayedComponents: .hourAndMinute)
                        }
                    }
                    if !task.done {
                        Section("On this device") {
                            Toggle("Remind me", isOn: $enabled)
                            if enabled {
                                DatePicker("Reminder time", selection: $time, displayedComponents: .hourAndMinute)
                                if let reminder, let fire = reminder.fireDate() {
                                    if fire <= .now {
                                        Button("Snooze 10 minutes") {
                                            store.snooze(reminder.id)
                                            editing = false
                                        }
                                    } else if reminder.snoozedUntil != nil {
                                        Text("Snoozed until \(fire.formatted(date: .abbreviated, time: .shortened))")
                                    }
                                }
                            }
                        }
                    }
                    if task.dueDate != nil {
                        Button("Clear due date", role: .destructive) { save(nil) }
                    }
                }
                .paperBackground()
                .navigationTitle("Due date")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { editing = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save(Todo.dayFormat().format(selection)) }
                    }
                }
            }
            .disabled(saving)
            .interactiveDismissDisabled(saving)
            .alert("Could not save", isPresented: Binding(get: { problem != nil }, set: { _ in problem = nil })) {
                Button("OK") { problem = nil }
            } message: { Text(problem ?? "") }
        }
    }

    private func save(_ date: String?) {
        let deadlineTime = date != nil && timed ? Todo.clockFormat().format(dueTime) : nil
        saving = true
        Task {
            defer { saving = false }
            do {
                var alert: Reminder?
                if let date, enabled, !task.done {
                    let clock = Calendar.current.dateComponents([.hour, .minute], from: time)
                    let candidate = Reminder(list: list, item: task.id, title: task.title, day: date,
                                             hour: clock.hour ?? 0, minute: clock.minute ?? 0)
                    if let existing = reminder, existing.day == date,
                       let fire = existing.fireDate(), Calendar.current.isDate(fire, equalTo: time, toGranularity: .minute) {
                        if task.dueTime != deadlineTime {
                            try store.saveDueDate(date, time: deadlineTime, reminder: existing, task: task, list: list)
                        }
                        editing = false
                        return
                    }
                    guard let fire = candidate.fireDate(), fire > .now else {
                        problem = "Choose a future reminder time or turn off Remind me."
                        return
                    }
                    guard try await ReminderNotifications.shared.authorize() else {
                        problem = "Allow notifications for KuToDo in Settings or turn off Remind me."
                        return
                    }
                    guard fire > .now else {
                        problem = "The selected time has passed. Choose a later time."
                        return
                    }
                    alert = candidate
                }
                try store.saveDueDate(date, time: deadlineTime, reminder: alert, task: task, list: list)
                editing = false
            } catch { problem = error.localizedDescription }
        }
    }
}
