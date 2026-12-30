import SwiftUI

struct NoteSection: View {
    let task: Todo
    let list: Int
    @Environment(Store.self) private var store
    @State private var base: String?
    @State private var draft = ""

    var body: some View {
        Section("Shared note") {
            if let base {
                TextField("Note", text: $draft, axis: .vertical)
                    .lineLimit(3...12)
                if task.note != base {
                    Text("This note changed while you were editing.").foregroundStyle(.secondary)
                    Text(task.note).textSelection(.enabled)
                }
                Text("\(draft.count) / 4,000").nunito(.caption1)
                Button("Save note", action: save).disabled(draft.count > 4000)
                Button("Cancel", role: .cancel) { self.base = nil }
            } else {
                if !task.note.isEmpty { Text(task.note).textSelection(.enabled) }
                Button(task.note.isEmpty ? "Add note" : "Edit note", action: edit)
            }
        }
    }

    private func edit() {
        base = task.note
        draft = task.note
    }

    private func save() {
        guard let base else { return }
        if store.edit(.note(task.id, base: base, text: draft), in: list) { self.base = nil }
    }
}
