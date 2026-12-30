import SwiftUI

struct DueDateLabel: View {
    let task: Todo

    var body: some View {
        if task.dueDate != nil {
            TimelineView(.everyMinute) { context in
                if let day = task.dueDay {
                    let overdue = task.isOverdue(at: context.date)
                    let date = day.formatted(date: .abbreviated, time: .omitted)
                    Label(overdue ? "Overdue · \(date)" : "Due \(date)", systemImage: "calendar")
                        .font(.caption.weight(overdue ? .semibold : .regular))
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

    var body: some View {
        Button {
            selection = task.dueDay ?? .now
            editing = true
        } label: {
            if task.dueDate == nil {
                Label("Set due date", systemImage: "calendar.badge.plus")
            } else {
                DueDateLabel(task: task)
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
        }
    }

    private func save(_ date: String?) {
        if date == task.dueDate || store.edit(.dueDate(task.id, date), in: list) {
            editing = false
        }
    }
}
