import SwiftUI

struct ListsView: View {
    let user: User
    @Environment(Store.self) private var store
    @State private var selected: Int?
    @State private var editMode: EditMode = .inactive
    @State private var showProfile = false
    @State private var creating = false
    @State private var name = ""

    var body: some View {
        let lists = store.data.lists
        NavigationSplitView {
            List(selection: editMode.isEditing ? nil : $selected) {
                SyncStatus()
                ListGroup(title: "Starred", lists: lists.filter(\.starred))
                ListGroup(title: "Lists", lists: lists.filter { !$0.starred })
            }
            .environment(\.editMode, $editMode)
            .paperBackground()
            .navigationTitle("KuToDo")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable { await store.refresh() }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showProfile = true } label: {
                        Avatar(name: user.username, key: user.picture)
                    }
                    .accessibilityLabel("Preferences")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("New list", systemImage: "plus") { creating = true }
                        .disabled(store.busy || !store.data.pending.isEmpty)
                        .alert("New list", isPresented: $creating) {
                            TextField("List name", text: $name)
                            Button("Create", action: create)
                                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || name.count > 60)
                            Button("Cancel", role: .cancel) { name = "" }
                        }
                }
                ToolbarItem {
                    Button(editMode.isEditing ? "Done" : "Reorder and star lists",
                           systemImage: editMode.isEditing ? "checkmark" : "arrow.up.arrow.down") {
                        withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                    }
                    .labelStyle(.iconOnly)
                }
            }
            .sheet(isPresented: $showProfile) { ProfileView() }
        } detail: {
            if let list = lists.first(where: { $0.id == selected }) {
                NavigationStack { BoardView(list: list) }.id(list.id)
            } else {
                ContentUnavailableView("Choose a list", systemImage: "checklist")
            }
        }
        .onChange(of: selected) { store.select(selected) }
        .onChange(of: lists) {
            if !lists.contains(where: { $0.id == selected }) { selected = nil }
        }
    }

    private func create() {
        let title = name
        Task {
            if await store.online({ api in _ = try await api.create(title) }) { name = "" }
        }
    }
}
