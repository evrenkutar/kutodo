import SwiftUI

struct CheckButton: View {
    let task: Todo
    let list: Int
    @Environment(Store.self) private var store

    var body: some View {
        Button {
            store.edit(.done(task.id, !task.done), in: list)
        } label: {
            Label(task.done ? "Reopen \(task.title)" : "Complete \(task.title)",
                  systemImage: task.done ? "checkmark.circle.fill" : "circle")
                .labelStyle(.iconOnly)
                .foregroundStyle(Palette.accent)
                .font(.title2)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.borderless)
    }
}
