import SwiftUI
import UniformTypeIdentifiers

private struct ListDrag: Codable, Transferable {
    let group: UUID
    let id: Int

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json).visibility(.ownProcess)
    }
}

struct ListGroup: View {
    let title: LocalizedStringResource
    let lists: [TodoList]
    @Environment(Store.self) private var store
    @Environment(\.editMode) private var editMode
    @State private var groupID = UUID()

    var body: some View {
        if !lists.isEmpty {
            Section {
                ForEach(lists) { list in
                    NavigationLink(value: list.id) {
                        HStack {
                            if lists.count > 1 && editMode?.wrappedValue.isEditing != true {
                                Image(systemName: "line.3.horizontal")
                                    .foregroundStyle(.secondary)
                                    .frame(width: 44, height: 44)
                                    .contentShape(.rect)
                                    .draggable(ListDrag(group: groupID, id: list.id)) {
                                        Text(list.name).padding().background(.regularMaterial, in: .rect(cornerRadius: 12))
                                    }
                                    .accessibilityLabel("Reorder \(list.name)")
                            }
                            if list.icon.isEmpty {
                                Image(systemName: list.starred ? "star.fill" : "list.bullet")
                                    .foregroundStyle(.tint)
                                    .accessibilityHidden(true)
                            } else {
                                Text(list.icon)
                            }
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
                .onMove(perform: move)
                .dropDestination(for: ListDrag.self) { items, destination in
                    guard let item = items.first, item.group == groupID,
                          let source = lists.firstIndex(where: { $0.id == item.id }) else { return }
                    move(from: IndexSet(integer: source), to: destination)
                }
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
