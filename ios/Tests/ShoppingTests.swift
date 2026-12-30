import Foundation
import Testing
@testable import KuToDoCore

@Test func shoppingDaysAndForecast() async throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: 36000))
    let week = 7 * 86400
    var tasks = (1...8).map { index in
        Todo(id: .number(index), title: "Milk", done: true,
             createdAt: index * week - 86400, doneAt: index * week)
    }
    let short = ShoppingHistory(tasks: Array(tasks.prefix(7)), calendar: calendar)
    let early = try await short.forecast()
    #expect(early == nil)
    tasks[0].subtasks = [Todo(id: .number(9), title: "Bread", done: true,
                              createdAt: week - 3600, doneAt: week - 3600)]
    tasks.append(Todo(id: .number(10), title: "Legacy", done: true))
    let history = ShoppingHistory(tasks: tasks, calendar: calendar)
    #expect(history.trips.count == 8)
    #expect(history.trips.first?.items == 2)
    #expect(history.trips.first?.waitDays == 0.5)
    let prediction = try await history.forecast()
    #expect(prediction == calendar.startOfDay(for: Date(timeIntervalSince1970: Double(week * 9))))
}

@Test func shoppingReplayAndRevocation() throws {
    let list = TodoList(id: 1, name: "Groceries", icon: "🛒", shared: true, starred: false)
    let board = Board(list: list, members: [], pictures: [:], tasks: [], errors: [])
    var state = Workspace(catalog: Catalog(lists: [list]), boards: [1: board])
    state.setShoppingList(true, in: 1)
    state.trackShopping(true, in: 1)
    let add = Edit(.add("Tea"), in: 1)
    let done = Edit(.done(.key(add.key), true), in: 1)
    state.pending = [add, done]
    var restored = try JSONDecoder().decode(Workspace.self, from: JSONEncoder().encode(state))
    #expect(restored.tracksShopping(1))
    let task = try #require(restored.board(1)?.tasks.first)
    #expect(task.createdAt != nil && task.createdAt == add.occurredAt)
    #expect(task.doneAt != nil && task.doneAt == done.occurredAt)
    #expect(try WireEdit.body(restored.pending) == WireEdit.body(state.pending))
    restored.pending.append(Edit(.done(task.id, false), in: 1))
    #expect(restored.board(1)?.tasks.first?.doneAt == nil)
    restored.update(Catalog())
    #expect(!restored.isShoppingList(1))
}

@Test func shoppingRequiresExplicitDesignation() {
    let cart = TodoList(id: 1, name: "Shopping", icon: "🛒", shared: true, starred: false)
    let plain = TodoList(id: 2, name: "Food", icon: "", shared: false, starred: false)
    var state = Workspace(catalog: Catalog(lists: [cart, plain]))
    state.trackShopping(true, in: 1)
    #expect(!state.isShoppingList(1))
    #expect(!state.tracksShopping(1))

    state.setShoppingList(true, in: 2)
    #expect(state.isShoppingList(2))
    #expect(!state.tracksShopping(2))
    state.trackShopping(true, in: 2)
    #expect(state.tracksShopping(2))
    state.setShoppingList(false, in: 2)
    #expect(!state.isShoppingList(2))
    #expect(!state.tracksShopping(2))
    state.setShoppingList(true, in: 2)
    #expect(!state.tracksShopping(2))
}
