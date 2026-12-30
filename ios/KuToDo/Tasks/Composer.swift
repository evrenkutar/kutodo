import SwiftUI

struct Composer: View {
    let list: Int
    let parent: ItemID?
    @State private var title = ""
    @Environment(Store.self) private var store
    @FocusState private var focused: Bool

    private var trimmed: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var valid: Bool { (1...200).contains(trimmed.count) }

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                TextField(parent == nil ? "Add a task" : "Add a subtask", text: $title)
                    .focused($focused)
                    .onSubmit(submit)
                    .submitLabel(.done)
                Button("Add", systemImage: "plus.circle.fill", action: submit)
                    .labelStyle(.iconOnly)
                    .font(.title)
                    .foregroundStyle(.black, Palette.olive)
                    .frame(minWidth: 44, minHeight: 44)
                    .disabled(!valid)
            }
            if trimmed.count > 200 {
                Text("Use up to 200 characters.").nunito(.caption1).foregroundStyle(.red)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Palette.card)
        .overlay(alignment: .top) { Rectangle().fill(Palette.sage).frame(height: 1) }
    }

    private func submit() {
        guard valid else { return }
        let change = parent.map { Change.step($0, trimmed) } ?? .add(trimmed)
        if store.edit(change, in: list) {
            title = ""
            focused = true
        }
    }
}
