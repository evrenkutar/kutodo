import SwiftUI

struct ListSettings: View {
    let listID: Int
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var username = ""
    @State private var removing: String?
    @State private var deleting = false
    @State private var cleaning = false

    var body: some View {
        NavigationStack {
            Form {
                SyncStatus()
                if let board = store.data.boards[listID] {
                    Section {
                        Toggle("Shopping list", isOn: Binding(
                            get: { store.data.isShoppingList(listID) },
                            set: { store.setShoppingList($0, in: listID) }
                        ))
                        if store.data.isShoppingList(listID) {
                            Toggle("Track shopping habits", isOn: Binding(
                                get: { store.data.tracksShopping(listID) },
                                set: { store.trackShopping($0, in: listID) }
                            ))
                        }
                    } footer: {
                        if store.data.isShoppingList(listID) {
                            Text("Estimate your next shopping day on this device using completed items from everyone on this list. Clearing completed items removes their history.")
                        } else {
                            Text("Mark this as a shopping list on this device to see habit tracking options.")
                        }
                    }
                    Group {
                        Section("List") {
                            TextField("Name", text: $name)
                            Button("Rename") { manage("rename", name) }
                                .disabled(name.isEmpty || name == board.list.name || name.count > 60)
                            Menu("Icon: \(board.list.icon)") {
                                ForEach(store.data.catalog.icons, id: \.self) { icon in
                                    Button(icon.isEmpty ? "No icon" : icon) { manage("icon", icon) }
                                }
                            }
                        }
                        Section("Members · All administrators") {
                            ForEach(board.members, id: \.self) { member in
                                HStack {
                                    Avatar(name: member, key: board.pictures[member] ?? "")
                                    Text(member)
                                    Spacer()
                                    if member != store.account?.session.user.username {
                                        Button("Remove access", systemImage: "person.badge.minus", role: .destructive) {
                                            removing = member
                                        }
                                        .labelStyle(.iconOnly)
                                    }
                                }
                            }
                            TextField("Username", text: $username)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Button("Share") { manage("share", username) }.disabled(username.isEmpty)
                        }
                        .confirmationDialog("Revoke access?", item: $removing) { member in
                            Button("Remove \(member)", role: .destructive) { manage("revoke", member) }
                        }
                        Section {
                            Button("Clear completed items", role: .destructive) { cleaning = true }
                                .confirmationDialog("Delete completed tasks and subtasks for everyone?", isPresented: $cleaning) {
                                    Button("Clear completed", role: .destructive) { manage("clear_completed") }
                                }
                            Button("Delete list", role: .destructive) { deleting = true }
                                .confirmationDialog("Delete list?", isPresented: $deleting) {
                                    Button("Delete for everyone", role: .destructive) { manage("delete") }
                                } message: { Text("Permanently remove \(board.list.name) and all its tasks.") }
                        }
                    }
                    .disabled(store.busy || !store.data.pending.isEmpty)
                    .onAppear { name = board.list.name }
                }
            }
            .paperBackground()
            .navigationTitle("List settings")
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private func manage(_ kind: String, _ value: String? = nil) {
        Task {
            guard await store.manage(listID, kind, value: value) else { return }
            if kind == "share" { username = "" }
            if kind == "delete" { dismiss() }
        }
    }
}
