import Foundation
import Testing
@testable import KuToDoCore

@Test(.enabled(if: ProcessInfo.processInfo.environment["KUTODO_TEST_PORT"] != nil))
func mobileRoundTrip() async throws {
    let environment = ProcessInfo.processInfo.environment
    let port = try #require(environment["KUTODO_TEST_PORT"].flatMap(UInt16.init))
    let url = try #require(URL(string: "http://127.0.0.1:\(port)"))
    let password = try #require(environment["KUTODO_TEST_PASSWORD"])
    let client = API(origin: url, token: nil)
    let login = try await client.login(username: "traveler", password: password)
    let guest = try await client.login(username: "friend", password: password)
    let owner = API(origin: url, token: login.token)
    let friend = API(origin: url, token: guest.token)
    let list = try await owner.create("Travel")
    let target = try await owner.create("Archive")
    try await owner.manage(list, kind: "share", value: "friend")
    let catalog = try await friend.catalog()
    #expect(catalog.lists.contains { $0.id == list && $0.shared })
    let photo = try await owner.savePicture(Data(repeating: 255, count: 96 * 96 * 4))
    let png = try await friend.picture(photo)
    #expect(png?.prefix(4) == Data([137, 80, 78, 71]))

    let add = Edit(.add("Pack"), in: list)
    let item = ItemID.key(add.key)
    let step = Edit(.step(item, "Passport"), in: list)
    let edits = [add, step, Edit(.done(.key(step.key), true), in: list),
                 Edit(.dueDate(item, "2028-02-29T17:15"), in: list),
                 Edit(.dueDate(.key(step.key), "2028-02-28T08:25"), in: list),
                 Edit(.note(item, base: "", text: "Tickets"), in: list),
                 Edit(.assign(item, "friend"), in: list), Edit(.starred(item, true), in: list),
                 Edit(.order(target: target, after: true), in: list)]
    // Drop the first response and replay the exact same edits.
    _ = try await owner.board(list, edits: edits)
    let result = try await owner.board(list, edits: edits)
    #expect(result.errors.isEmpty)
    #expect(result.tasks.count == 1)
    let task = try #require(result.tasks.first)
    #expect(task.id == item && task.starred && task.note == "Tickets")
    #expect(task.stepIDs == [.key(step.key)])
    #expect(task.steps.first?.done == true)
    #expect(task.dueDate == "2028-02-29")
    #expect(task.steps.first?.dueDate == "2028-02-28")
    #expect(task.dueTime == "17:15")
    #expect(task.steps.first?.dueTime == "08:25")
    #expect(task.assignee == "friend")
    let copy = Edit(.transfer(item, destination: target, copy: true, note: task.note, steps: task.stepIDs), in: list)
    let cloned = try await owner.board(list, edits: [copy])
    #expect(cloned.errors.isEmpty)
    let archive = try await owner.board(target)
    #expect(archive.tasks.first?.note == task.note)
    #expect(archive.tasks.first?.dueDate == task.dueDate)
    #expect(archive.tasks.first?.steps.first?.dueDate == task.steps.first?.dueDate)
    #expect(archive.tasks.first?.dueTime == task.dueTime)
    #expect(archive.tasks.first?.steps.first?.dueTime == task.steps.first?.dueTime)

    let shared = try await friend.board(list)
    let other = try #require(shared.tasks.first)
    #expect(!other.starred && other.id != item)
    #expect(other.dueDate == task.dueDate)
    #expect(other.dueTime == task.dueTime)
    let cleared = try await friend.board(list, edits: [Edit(.dueDate(other.id, nil), in: list)])
    #expect(cleared.errors.isEmpty)
    #expect(cleared.tasks.first?.dueDate == nil)
    #expect(cleared.tasks.first?.dueTime == nil)
    let draft = Edit(.note(other.id, base: "Tickets", text: "My draft"), in: list)
    _ = try await owner.board(list, edits: [Edit(.note(item, base: "Tickets", text: "New"), in: list)])
    var workspace = Workspace(pending: [draft, Edit(.done(other.id, true), in: list)])
    let batch = try workspace.batch()
    try workspace.accept(try await friend.board(list, edits: batch), sent: batch)
    #expect(workspace.issues.first?.draft == "My draft")
    #expect(workspace.boards[list]?.tasks.first?.done == true)
    try await owner.manage(list, kind: "revoke", value: "friend")
    do {
        _ = try await friend.board(list, edits: [Edit(.add("Late"), in: list)])
        Issue.record("A revoked member could still edit the list")
    } catch APIError.unavailable { }
    let removed = try await owner.board(list, edits: [Edit(.delete(item, steps: task.stepIDs), in: list)])
    #expect(removed.tasks.isEmpty)
    try await friend.logout()
    try await owner.logout()
    do {
        _ = try await owner.user()
        Issue.record("Signed out session was accepted")
    } catch APIError.unauthorized { }
}
