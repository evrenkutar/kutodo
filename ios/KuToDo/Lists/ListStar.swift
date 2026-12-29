import SwiftUI

struct ListStar: View {
    let list: TodoList
    @Environment(Store.self) private var store

    var body: some View {
        Button(list.starred ? "Unstar list" : "Star list", systemImage: list.starred ? "star.fill" : "star") {
            Task { _ = await store.manage(list.id, "toggle_star") }
        }
        .disabled(store.busy || !store.data.pending.isEmpty)
    }
}
