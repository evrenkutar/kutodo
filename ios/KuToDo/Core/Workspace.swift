import Foundation

struct Workspace: Codable, Equatable, Sendable {
    var catalog = Catalog()
    var boards: [Int: Board] = [:]
    var pending: [Edit] = []
    var issues: [SyncIssue] = []
    var destinations: Set<Int> = []
    // Absent in snapshots saved before local reminders were introduced.
    var reminders: [Reminder]?
    // Only explicitly designated shopping lists have an entry. The value is the tracking opt-in.
    private(set) var shoppingTracking: [Int: Bool]?

    func isShoppingList(_ id: Int) -> Bool {
        shoppingTracking?[id] != nil
    }

    func tracksShopping(_ id: Int) -> Bool {
        shoppingTracking?[id] == true
    }

    mutating func setShoppingList(_ enabled: Bool, in list: Int) {
        guard catalog.lists.contains(where: { $0.id == list }) else { return }
        var settings = shoppingTracking ?? [:]
        settings[list] = enabled ? tracksShopping(list) : nil
        shoppingTracking = settings
    }

    mutating func trackShopping(_ enabled: Bool, in list: Int) {
        guard isShoppingList(list) else { return }
        shoppingTracking?[list] = enabled
    }

    var lists: [TodoList] {
        var result = catalog.lists
        for edit in pending {
            guard case .order(let target, let after) = edit.change,
                  let from = result.firstIndex(where: { $0.id == edit.list }),
                  let to = result.firstIndex(where: { $0.id == target }), from != to,
                  result[from].starred == result[to].starred else { continue }
            let list = result.remove(at: from)
            result.insert(list, at: to - (from < to ? 1 : 0) + (after ? 1 : 0))
        }
        return result
    }

    func board(_ id: Int) -> Board? {
        guard var board = boards[id] else { return nil }
        for edit in pending where edit.list == id { board.apply(edit) }
        return board
    }

    func batch() throws -> [Edit] {
        guard let list = pending.first?.list else { return [] }
        var edits = Array(pending.prefix(50).prefix { $0.list == list })
        while try WireEdit.body(edits).count > 1_000_000 {
            guard edits.count > 1 else { throw APIError.tooLarge }
            edits.removeLast(edits.count / 2)
        }
        return edits
    }

    mutating func accept(_ board: Board, sent: [Edit]) throws {
        guard pending.starts(with: sent), sent.allSatisfy({ $0.list == board.list.id }) else {
            throw APIError.invalidResponse
        }
        for edit in sent {
            if let error = board.errors.first(where: { $0.key == edit.key }) {
                issues.append(SyncIssue(edit, message: error.message))
            } else if case .transfer(_, let target, _, _, _) = edit.change {
                destinations.insert(target)
            }
        }
        // Commit order edits locally until the next catalog refresh.
        var applied = self
        applied.pending = sent
        catalog.lists = applied.lists
        pending.removeFirst(sent.count)
        boards[board.list.id] = board
        destinations.remove(board.list.id)
    }

    mutating func update(_ catalog: Catalog) {
        let visible = Set(catalog.lists.map(\.id))
        for id in Set(self.catalog.lists.map(\.id)).union(boards.keys).union(pending.map(\.list))
            .subtracting(visible) {
            remove(id)
        }
        self.catalog = catalog
        destinations.formIntersection(visible)
    }

    mutating func remove(_ id: Int) {
        catalog.lists.removeAll { $0.id == id }
        boards[id] = nil
        shoppingTracking?[id] = nil
        destinations.remove(id)
        for edit in pending where edit.list == id {
            issues.append(SyncIssue(edit, message: "List unavailable. This edit could not be synced."))
        }
        pending.removeAll { $0.list == id }
    }
}
