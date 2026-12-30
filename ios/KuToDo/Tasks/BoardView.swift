import SwiftUI

struct BoardView: View {
    let list: TodoList
    @Environment(Store.self) private var store
    @State private var completed = false
    @State private var settings = false
    @State private var selected: ItemID?

    var body: some View {
        let board = store.data.board(list.id)
        List {
            SyncStatus()
            if let board {
                let open = board.tasks.filter { !$0.done }
                let done = board.tasks.filter(\.done)
                if store.data.shoppingLists?.contains(list.id) == true {
                    ShoppingSummary(tasks: board.tasks)
                }
                if board.tasks.isEmpty {
                    ContentUnavailableView("No tasks yet", systemImage: "checklist", description: Text("Add a task below."))
                } else {
                    Section("Open · \(open.count)") {
                        ForEach(open) { task in
                            TaskRow(task: task, list: list.id, pictures: board.pictures, selection: $selected)
                        }
                    }
                    if !done.isEmpty {
                        Section {
                            DisclosureGroup("Completed · \(done.count)", isExpanded: $completed) {
                                ForEach(done) { task in
                                    TaskRow(task: task, list: list.id, pictures: board.pictures, selection: $selected)
                                }
                            }
                        }
                    }
                }
            } else if store.busy {
                ProgressView("Loading tasks")
            } else {
                Button("Load tasks", systemImage: "arrow.clockwise") { Task { await store.refresh() } }
            }
        }
        .paperBackground()
        .refreshable { await store.refresh() }
        .navigationTitle(list.name)
        .navigationDestination(item: $selected) { id in TaskView(list: list.id, id: id) }
        .toolbar {
            ListStar(list: list)
            Button("List settings", systemImage: "gearshape") { settings = true }
                .disabled(board == nil)
        }
        .sheet(isPresented: $settings) { ListSettings(listID: list.id) }
        .safeAreaInset(edge: .bottom) {
            if board != nil { Composer(list: list.id, parent: nil) }
        }
    }
}
