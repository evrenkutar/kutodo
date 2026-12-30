import SwiftUI

struct StepRow: View {
    let step: Todo
    let list: Int
    @Environment(Store.self) private var store

    var body: some View {
        HStack {
            CheckButton(task: step, list: list)
            VStack(alignment: .leading, spacing: 4) {
                Text(step.title).strikethrough(step.done)
                DueDateButton(task: step, list: list).nunito(.subheadline)
            }
        }
        .swipeActions(allowsFullSwipe: false) {
            Button("Delete subtask", systemImage: "trash", role: .destructive) {
                store.edit(.delete(step.id, steps: []), in: list)
            }
        }
    }
}
