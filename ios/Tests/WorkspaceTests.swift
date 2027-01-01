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

@Test func offlineDueDatesReplayInOrder() throws {
    let add = Edit(.add("Trip"), in: 1)
    let id = ItemID.key(add.key)
    let step = Edit(.step(id, "Pack"), in: 1)
    let child = ItemID.key(step.key)
    let pending = [add, step, Edit(.dueDate(id, "2028-02-29T23:59"), in: 1),
                   Edit(.dueDate(child, "2028-02-28T00:05"), in: 1)]
    var state = Workspace(boards: [1: board], pending: pending)
    let ack = try #require(state.board(1))
    #expect(ack.tasks.first?.dueDate == "2028-02-29")
    #expect(ack.tasks.first?.steps.first?.dueDate == "2028-02-28")
    #expect(ack.tasks.first?.dueTime == "23:59")
    #expect(ack.tasks.first?.steps.first?.dueTime == "00:05")
    state.pending += [Edit(.dueDate(child, nil), in: 1), Edit(.dueDate(id, "2028-03-01"), in: 1)]
    var restored = try JSONDecoder().decode(Workspace.self, from: JSONEncoder().encode(state))
    #expect(try WireEdit.body(restored.batch()) == WireEdit.body(state.batch()))
    try restored.accept(ack, sent: pending)
    let task = try #require(restored.board(1)?.tasks.first)
    #expect(task.dueDate == "2028-03-01")
    #expect(task.steps.first?.dueDate == nil)
    #expect(task.dueTime == nil)
    #expect(task.steps.first?.dueTime == nil)
}

@Test func dueDateEditsAndWireFormat() throws {
    let json = #"{"id":3,"title":"Trip","note":"","starred":false,"done":false,"due_date":"2028-01-01"}"#
    let task = try JSONDecoder().decode(Todo.self, from: Data(json.utf8))
    #expect(task.dueDate == "2028-01-01")
    var snapshot = board
    snapshot.tasks = [task]
    let change = Edit(.dueDate(task.id, "2028-01-02T12:34"), in: 1)
    let clear = Edit(.dueDate(task.id, nil), in: 1)
    snapshot.apply(change)
    #expect(snapshot.tasks.first?.dueDate == "2028-01-02")
    snapshot.apply(clear)
    #expect(snapshot.tasks.first?.dueDate == nil)
    let body = try WireEdit.body([change, clear])
    let request = try #require(JSONSerialization.jsonObject(with: body) as? [String: [[String: Any]]])
    let operations = try #require(request["operations"])
    #expect(operations.map { $0["kind"] as? String } == ["set_due_date", "set_due_date"])
    #expect(operations.map { $0["id"] as? Int } == [3, 3])
    #expect(operations.map { $0["value"] as? String } == ["2028-01-02T12:34", ""])
}

@Test func dueDatesFollowLocalMidnight() throws {
    var task = Todo(id: .number(1), title: "Travel", dueDate: "2028-02-29")
    let west = try #require(TimeZone(secondsFromGMT: -8 * 3600))
    let east = try #require(TimeZone(secondsFromGMT: 11 * 3600))
    let midnight = try Date("2028-03-01T00:00:00+11:00", strategy: .iso8601)
    #expect(!task.isOverdue(at: midnight.addingTimeInterval(-1), in: east))
    #expect(task.isOverdue(at: midnight, in: east))
    #expect(!task.isOverdue(at: midnight, in: west))
    #expect(try Todo.dayFormat(in: east).parse("2028-03-01") == midnight)
    task.done = true
    #expect(!task.isOverdue(at: midnight, in: east))
}

@Test func overdueAfterLocalDueMinute() throws {
    let json = #"{"id":3,"title":"Trip","note":"","starred":false,"done":false,"due_date":"2028-01-01","due_time":"00:05"}"#
    var task = try JSONDecoder().decode(Todo.self, from: Data(json.utf8))
    let clock = try #require(task.dueClock)
    #expect(Todo.clockFormat().format(clock) == "00:05")
    let zone = try #require(TimeZone(secondsFromGMT: 3600))
    let late = try Date("2028-01-01T00:06:00+01:00", strategy: .iso8601)
    #expect(!task.isOverdue(at: late.addingTimeInterval(-1), in: zone))
    #expect(task.isOverdue(at: late, in: zone))
    #expect(!task.isOverdue(at: late, in: .gmt))
    task.done = true
    #expect(!task.isOverdue(at: late, in: zone))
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
