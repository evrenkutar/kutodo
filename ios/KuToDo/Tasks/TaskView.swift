import SwiftUI

struct TaskView: View {
    let list: Int
    let id: ItemID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var deleting: Todo?
    @State private var completed = false

    var body: some View {
        if let board = store.data.board(list), let task = board.tasks.first(where: { $0.id == id }) {
            Form {
                SyncStatus()
                Section {
                    HStack {
                        CheckButton(task: task, list: list)
                        Text(task.title).nunito(.headline)
                    }
                    DueDateButton(task: task, list: list)
                    if board.members.count > 1 {
                        Menu {
                            Button("Unassign") { store.edit(.assign(id, ""), in: list) }
                            ForEach(board.members, id: \.self) { name in
                                Button(name) { store.edit(.assign(id, name), in: list) }
                            }
                        } label: {
                            LabeledContent("Assign to", value: task.assignee ?? "Nobody")
                        }
                    }
                }
                NoteSection(task: task, list: list)
                Section("Subtasks") {
                    ForEach(task.steps.filter { !$0.done }) { step in
                        StepRow(step: step, list: list)
                    }
                    let finished = task.steps.filter(\.done)
                    if !finished.isEmpty {
                        DisclosureGroup("Completed · \(finished.count)", isExpanded: $completed) {
                            ForEach(finished) { step in StepRow(step: step, list: list) }
                        }
                    }
                }
                TransferSection(task: task, list: list)
                Button("Delete task", role: .destructive) { deleting = task }
                    .confirmationDialog("Delete task and all its subtasks?", item: $deleting) { confirmed in
                        Button("Delete for everyone", role: .destructive) {
                            if store.edit(.delete(id, steps: confirmed.stepIDs), in: list) { dismiss() }
                        }
                    } message: { confirmed in Text(confirmed.title) }
            }
            .paperBackground()
            .navigationTitle("Task")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) { Composer(list: list, parent: id) }
        } else {
            ContentUnavailableView("Task unavailable", systemImage: "checklist")
        }
    }
}
