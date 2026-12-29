import Foundation
import Testing
@testable import KuToDoCore

private let list = TodoList(id: 1, name: "Travel", icon: "", shared: true, starred: false)
private let board = Board(list: list, members: ["alice"], pictures: [:], tasks: [], errors: [])

@Test func offlineReplayAndRetry() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let user = User(id: 7, username: "alice", expires: 0, picture: "")
    let session = Session(token: "", user: user)
    var account = Account(origin: try API.server("https://a.example"), session: session)
    let cache = Cache(account, root: root)
    var state = try cache.load()
    state.boards[1] = board
    let add = Edit(.add("Pack"), in: 1)
    let id = ItemID.key(add.key)
    let step = Edit(.step(id, "Bag"), in: 1)
    state.pending = [add, step, Edit(.done(.key(step.key), true), in: 1),
                     Edit(.assign(id, "alice"), in: 1), Edit(.starred(id, true), in: 1)]
    let sent = try state.batch()
    try cache.save(state)
    var restored = try cache.load()
    #expect(try WireEdit.body(restored.batch()) == WireEdit.body(sent))
    let ack = try #require(restored.board(1))
    let item = try #require(ack.tasks.first)
    #expect(item.starred && item.assignee == "alice")
    #expect(item.steps.first?.done == true)
    let followUp = Edit(.note(id, base: "", text: "Passport"), in: 1)
    restored.pending.append(followUp)
    try restored.accept(ack, sent: sent)
    #expect(restored.pending == [followUp])
    #expect(restored.board(1)?.tasks.first?.note == "Passport")
    #expect(restored.boards[1]?.tasks.first?.note == "")
    account.session = Session(token: "", user: User(id: 8, username: "bob", expires: 0, picture: ""))
    #expect(try Cache(account, root: root).load() == Workspace())
    let other = Account(origin: try API.server("https://b.example"), session: session)
    #expect(try Cache(other, root: root).load() == Workspace())
    try cache.clear()
    #expect(try cache.load() == Workspace())
}

@Test func conflictsAndRevocation() throws {
    let id = ItemID.number(42)
    var response = board
    response.tasks = [Todo(id: id, title: "Buy", done: true, note: "Their note", subtasks: [])]
    let note = Edit(.note(id, base: "", text: "My note"), in: 1)
    let check = Edit(.done(id, true), in: 1)
    response.errors = [Rejection(key: note.key, message: "Conflict")]
    var state = Workspace(pending: [note, check])
    try state.accept(response, sent: [note, check])
    #expect(state.pending.isEmpty)
    #expect(state.board(1)?.tasks.first?.note == "Their note")
    #expect(state.issues.first?.draft == "My note")
    let other = Edit(.add("Elsewhere"), in: 2)
    state.pending = [Edit(.note(id, base: "Their note", text: "New draft"), in: 1), other]
    state.remove(1)
    #expect(state.board(1) == nil)
    #expect(state.pending == [other])
    #expect(state.issues.last?.draft == "New draft")
}

@Test func boundedOrderedBatches() throws {
    let first = Edit(.add("One"), in: 1)
    var state = Workspace(pending: [first, Edit(.add("Two"), in: 2), Edit(.add("Three"), in: 1)])
    #expect(try state.batch() == [first])
    state.pending = (0..<55).map { Edit(.add(String($0)), in: 1) }
    #expect(try state.batch().count == 50)
    let large = String(repeating: "🙂", count: 4000)
    state.pending = (0..<50).map { Edit(.note(.number($0), base: large, text: large), in: 1) }
    #expect(try WireEdit.body(state.batch()).count <= 1_000_000)
}

@Test func orderingIsGroupScoped() {
    let second = TodoList(id: 2, name: "Other", icon: "", shared: false, starred: false)
    let star = TodoList(id: 3, name: "Pinned", icon: "", shared: false, starred: true)
    var state = Workspace(catalog: Catalog(lists: [star, list, second]))
    state.pending = [Edit(.order(target: 2, after: true), in: 1), Edit(.order(target: 3, after: false), in: 1)]
    #expect(state.lists.map(\.id) == [3, 2, 1])
}

@Test func originValidation() throws {
    #expect(try API.server("https://Example.com:443/").absoluteString == "https://example.com")
    for bad in ["http://example.com", "https://user@example.com", "https://a.example/path", "https://a.example?query"] {
        #expect(throws: APIError.self) { try API.server(bad) }
    }
}
