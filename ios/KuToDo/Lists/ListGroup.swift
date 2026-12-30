import SwiftUI

struct ListGroup: View {
    let title: LocalizedStringResource
    let lists: [TodoList]
    @Environment(Store.self) private var store
    @Environment(\.editMode) private var editMode

    var body: some View {
        if !lists.isEmpty {
            Section {
                ForEach(lists) { list in
                    if editMode?.wrappedValue.isEditing == true {
                        HStack {
                            Text(list.name)
                            Spacer()
                            ListStar(list: list)
                                .labelStyle(.iconOnly)
                                .buttonStyle(.borderless)
                                .accessibilityHint(list.name)
                        }
                        .listRowBackground(Palette.card)
                    } else {
                        NavigationLink(value: list.id) {
                            HStack {
                                Text(list.name)
                                Spacer()
                                if list.shared {
                                    Image(systemName: "person.2.fill").font(.caption).accessibilityLabel("Shared")
                                }
                                if let board = store.data.board(list.id) {
                                    Text(board.tasks.count(where: { !$0.done }), format: .number)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                        .accessibilityLabel("Open tasks")
                                }
                            }
                        }
                        .listRowBackground(Palette.card)
                        .swipeActions { ListStar(list: list) }
                    }
                }
                .onMove(perform: move)
                .moveDisabled(editMode?.wrappedValue.isEditing != true)
            } header: { Text(title) }
        }
    }

    private func move(from offsets: IndexSet, to destination: Int) {
        guard let source = offsets.first, offsets.count == 1 else { return }
        let after = destination > source
        let target = after ? destination - 1 : destination
        guard source != target, lists.indices.contains(target) else { return }
        store.edit(.order(target: lists[target].id, after: after), in: lists[source].id)
    }
}
