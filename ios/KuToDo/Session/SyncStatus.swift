import SwiftUI

struct SyncStatus: View {
    @Environment(Store.self) private var store
    @State private var reviewing = false

    var body: some View {
        if store.offline || !store.data.pending.isEmpty {
            Button { Task { await store.refresh() } } label: {
                VStack(alignment: .leading) {
                    Label(store.offline ? "Offline · Retry" : "Syncing", systemImage: store.offline ? "wifi.slash" : "arrow.triangle.2.circlepath")
                    if !store.data.pending.isEmpty {
                        Text("Pending edits: \(store.data.pending.count)").nunito(.caption1)
                    }
                }
            }
        }
        if let message = store.message {
            VStack(alignment: .leading) {
                Text(message)
                Button("Dismiss") { store.message = nil }
            }
        }
        if !store.data.issues.isEmpty {
            Button("Review sync issues (\(store.data.issues.count))", systemImage: "exclamationmark.triangle") {
                reviewing = true
            }
            .sheet(isPresented: $reviewing) { IssuesView() }
        }
    }
}
