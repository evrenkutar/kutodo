import SwiftUI

struct IssuesView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(store.data.issues) { issue in
                VStack(alignment: .leading, spacing: 12) {
                    Text(issue.message)
                    if let draft = issue.draft {
                        if let board = store.data.boards[issue.list],
                           let task = board.tasks.first(where: { $0.id == issue.task }) {
                            Text("\(board.list.name) / \(task.title)").font(.headline)
                            Text("Server note").font(.caption)
                            Text(task.note).textSelection(.enabled)
                        }
                        Text("Your draft").font(.caption)
                        Text(draft).textSelection(.enabled)
                        ShareLink(item: draft)
                    }
                    Button("Dismiss issue", role: .destructive) { store.dismiss(issue) }
                        .buttonStyle(.bordered)
                }
                .padding(.vertical)
            }
            .paperBackground()
            .navigationTitle("Sync issues")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
