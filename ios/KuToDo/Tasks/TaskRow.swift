import SwiftUI

struct TaskRow: View {
    let task: Todo
    let list: Int
    let pictures: [String: String]
    @Binding var selection: ItemID?
    @Environment(Store.self) private var store

    var body: some View {
        let card = RoundedRectangle(cornerRadius: 12, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 4) {
                CheckButton(task: task, list: list)
                Button { selection = task.id } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(task.title).strikethrough(task.done)
                        DueDateLabel(task: task)
                        if !task.note.isEmpty {
                            Text(task.note).nunito(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                        }
                        if let person = task.assignee {
                            HStack {
                                Avatar(name: person, key: pictures[person] ?? "")
                                Text(person).nunito(.caption1)
                            }
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                Button {
                    store.edit(.starred(task.id, !task.starred), in: list)
                } label: {
                    Label(task.starred ? "Unstar task" : "Star task", systemImage: task.starred ? "star.fill" : "star")
                        .labelStyle(.iconOnly)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityHint(task.title)
            }
            ForEach(task.steps) { step in
                HStack {
                    CheckButton(task: step, list: list)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.title).strikethrough(step.done).nunito(.subheadline)
                        DueDateLabel(task: step)
                    }
                }
                .padding(.leading, 32)
            }
        }
        .padding(4)
        .background {
            card.fill(Palette.card)
                .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
        }
        .overlay { card.strokeBorder(Palette.sage, lineWidth: 1).allowsHitTesting(false) }
        .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}
