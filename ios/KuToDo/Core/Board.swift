struct Board: Codable, Equatable, Sendable {
    let list: TodoList
    let members: [String]
    let pictures: [String: String]
    var tasks: [Todo]
    var errors: [Rejection]

    mutating func apply(_ edit: Edit) {
        switch edit.change {
        case .add(let title):
            guard !tasks.contains(where: { $0.id == .key(edit.key) }) else { return }
            let index = tasks.firstIndex { !$0.starred } ?? tasks.endIndex
            tasks.insert(Todo(id: .key(edit.key), title: title, createdAt: edit.occurredAt, subtasks: []), at: index)
        case .step(let id, let title):
            guard let i = index(id), !tasks[i].stepIDs.contains(.key(edit.key)) else { return }
            tasks[i].subtasks?.insert(Todo(id: .key(edit.key), title: title, createdAt: edit.occurredAt), at: 0)
        case .done(let id, let flag):
            if let i = index(id) {
                tasks[i].setDone(flag, at: edit.occurredAt)
            } else if let (i, j) = stepIndex(id) {
                tasks[i].subtasks?[j].setDone(flag, at: edit.occurredAt)
            }
        case .dueDate(let id, let date):
            if let i = index(id) {
                tasks[i].setDeadline(date)
            } else if let (i, j) = stepIndex(id) {
                tasks[i].subtasks?[j].setDeadline(date)
            }
        case .starred(let id, let flag):
            guard let i = index(id), tasks[i].starred != flag else { return }
            var task = tasks.remove(at: i)
            task.starred = flag
            let position = flag ? 0 : (tasks.firstIndex { !$0.starred } ?? tasks.endIndex)
            tasks.insert(task, at: position)
        case .assign(let id, let name):
            if let i = index(id) { tasks[i].assignee = name.isEmpty ? nil : name }
        case .note(let id, _, let text):
            if let i = index(id) { tasks[i].note = text }
        case .transfer(let id, _, false, _, _), .delete(let id, _):
            if let i = index(id) {
                tasks.remove(at: i)
            } else if let (i, j) = stepIndex(id) {
                tasks[i].subtasks?.remove(at: j)
            }
        case .transfer, .order: break
        }
    }

    private func index(_ id: ItemID) -> Int? {
        tasks.firstIndex { $0.id == id }
    }

    private func stepIndex(_ id: ItemID) -> (Int, Int)? {
        for i in tasks.indices {
            if let j = tasks[i].steps.firstIndex(where: { $0.id == id }) { return (i, j) }
        }
        return nil
    }
}
