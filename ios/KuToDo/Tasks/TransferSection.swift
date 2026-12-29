import SwiftUI

struct TransferSection: View {
    let task: Todo
    let list: Int
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var destination: TodoList?

    var body: some View {
        let others = store.data.lists.filter { $0.id != list }
        if !others.isEmpty {
            Section {
                Menu("Move or clone", systemImage: "folder") {
                    ForEach(others) { target in
                        Button(target.name) { destination = target }
                    }
                }
                .confirmationDialog("Include saved note and subtasks?", item: $destination) { target in
                    Button("Move to \(target.name)") { transfer(to: target, copy: false) }
                    Button("Clone to \(target.name)") { transfer(to: target, copy: true) }
                } message: { target in
                    Text("Everyone on \(target.name) will see this task after sync.")
                }
            }
        }
    }

    private func transfer(to target: TodoList, copy: Bool) {
        let change = Change.transfer(task.id, destination: target.id, copy: copy, note: task.note, steps: task.stepIDs)
        if store.edit(change, in: list) { dismiss() }
    }
}
