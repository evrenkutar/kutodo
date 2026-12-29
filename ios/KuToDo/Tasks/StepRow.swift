import SwiftUI

struct StepRow: View {
    let step: Todo
    let list: Int
    @Environment(Store.self) private var store

    var body: some View {
        HStack {
            CheckButton(task: step, list: list)
            Text(step.title).strikethrough(step.done)
        }
        .swipeActions(allowsFullSwipe: false) {
            Button("Delete subtask", systemImage: "trash", role: .destructive) {
                store.edit(.delete(step.id, steps: []), in: list)
            }
        }
    }
}
