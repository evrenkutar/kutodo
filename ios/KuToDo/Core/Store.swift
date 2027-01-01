import Foundation
import Observation

@MainActor @Observable
final class Store {
    private(set) var account: Account?
    private(set) var data = Workspace() {
        didSet {
            if oldValue.reminders != data.reminders { remindersChanged?() }
        }
    }
    @ObservationIgnored var remindersChanged: (() -> Void)?
    private(set) var busy = false
    private(set) var offline = false
    private(set) var selection: Int?
    var message: String?

    private let vault: any Vault
    private var reload = false
    private var signingOut = false
    @ObservationIgnored private var retry: Task<Void, Never>?

    init(vault: any Vault) {
        self.vault = vault
        do {
            if let saved = try vault.read(), !saved.session.expired {
                data = try Cache(saved).load()
                account = saved
            }
        } catch { message = error.localizedDescription }
    }

    var canSignOut: Bool { !busy && data.pending.isEmpty && data.issues.isEmpty }

    func signIn(server: String, name: String, password: String) async {
        guard !busy, account == nil else { return }
        busy = true
        defer { busy = false }
        do {
            let origin = try API.server(server)
            let session = try await API(origin: origin, token: nil).login(username: name, password: password)
            let new = Account(origin: origin, session: session)
            let workspace = try Cache(new).load()
            try vault.write(new)
            data = workspace
            account = new
            message = nil
            scheduleRefresh()
        } catch APIError.unauthorized {
            message = "Incorrect username or password."
        } catch { message = error.localizedDescription }
    }

    func signOut() async {
        guard let account, canSignOut else { return }
        busy = true
        signingOut = true
        defer { busy = false; signingOut = false }
        do {
            do { try await account.api.logout() } catch APIError.unauthorized { }
            try Cache(account).clear()
            try vault.write(nil)
            lock()
        } catch { message = error.localizedDescription }
    }

    private func lock() {
        retry?.cancel()
        account = nil
        selection = nil
        data = Workspace()
        message = nil
        reload = false
        offline = false
    }

    private func commit(_ change: (inout Workspace) throws -> Void) throws {
        guard let account else { throw APIError.unauthorized }
        var next = data
        try change(&next)
        next.reconcileReminders()
        guard next != data else { return }
        try Cache(account).save(next)
        data = next
    }

    @discardableResult
    func edit(_ change: Change, in list: Int) -> Bool {
        guard !signingOut, data.catalog.lists.contains(where: { $0.id == list }) else { return false }
        do {
            let edit = Edit(change, in: list)
            guard try WireEdit.body([edit]).count <= 1_000_000 else { throw APIError.tooLarge }
            try commit { $0.pending.append(edit) }
            scheduleRefresh()
            return true
        } catch {
            message = error.localizedDescription
            return false
        }
    }

    func setShoppingList(_ enabled: Bool, in list: Int) {
        guard !signingOut, account?.session.expired == false else { return }
        do { try commit { $0.setShoppingList(enabled, in: list) } }
        catch { message = error.localizedDescription }
    }

    func trackShopping(_ enabled: Bool, in list: Int) {
        guard !signingOut, account?.session.expired == false else { return }
        do { try commit { $0.trackShopping(enabled, in: list) } }
        catch { message = error.localizedDescription }
    }

    func saveDueDate(_ date: String?, time: String?, reminder: Reminder?, task: Todo, list: Int) throws {
        guard !signingOut, let account, !account.session.expired,
              data.catalog.lists.contains(where: { $0.id == list }),
              let board = data.board(list), board.tasks.contains(where: {
                  $0 == task || $0.steps.contains(task)
              }) else { throw APIError.unavailable }
        let changed = date != task.dueDate || time != task.dueTime
        try commit { workspace in
            if changed {
                let value = date.map { $0 + (time.map { "T" + $0 } ?? "") }
                workspace.pending.append(Edit(.dueDate(task.id, value), in: list))
            }
            workspace.setReminder(reminder, for: task.id, in: list)
        }
        if changed { scheduleRefresh() }
    }

    func snooze(_ id: String) {
        guard !signingOut, account?.session.expired == false else { return }
        do { try commit { $0.snooze(id) } }
        catch { message = error.localizedDescription }
    }

    func dismiss(_ issue: SyncIssue) {
        do { try commit { $0.issues.removeAll { $0.id == issue.id } } }
        catch { message = error.localizedDescription }
    }

    func select(_ id: Int?) {
        selection = id
        if id != nil { scheduleRefresh() }
    }

    private func scheduleRefresh() {
        Task { await refresh() }
    }

    // One writer at a time. Edits may append during any await. Only remove the
    // acknowledged prefix and project the rest over the returned snapshot.
    func refresh() async {
        guard let account else { return }
        reload = true
        guard !busy else { return }
        busy = true
        defer { busy = false }
        retry?.cancel()
        do {
            repeat {
                reload = false
                if account.session.expired { throw APIError.unauthorized }
                let api = account.api
                while !data.pending.isEmpty {
                    let batch = try data.batch()
                    guard let first = batch.first else { break }
                    try await fetch(api, list: first.list, edits: batch)
                }
                let catalog = try await api.catalog()
                try commit { $0.update(catalog) }
                var targets = data.destinations
                targets.formUnion(data.reminders?.map(\.list) ?? [])
                if let selection, catalog.lists.contains(where: { $0.id == selection }) {
                    targets.insert(selection)
                }
                for id in targets { try await fetch(api, list: id) }
                offline = false
            } while reload || !data.pending.isEmpty
        } catch { failed(error) }
    }

    private func fetch(_ api: API, list: Int, edits: [Edit] = []) async throws {
        do {
            let board = try await api.board(list, edits: edits)
            try commit { try $0.accept(board, sent: edits) }
        } catch APIError.unavailable {
            try commit { $0.remove(list) }
            message = "List unavailable. Check your access."
        }
    }

    private func failed(_ error: Error) {
        switch error {
        case APIError.unauthorized:
            lock()
            try? vault.write(nil)
            message = "Session expired. Sign in to the same server and account to resume sync."
        case is URLError:
            offline = true
            retry?.cancel()
            retry = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(15)) } catch { return }
                self?.retry = nil
                await self?.refresh()
            }
        default: message = error.localizedDescription
        }
    }

    // Unlike queue operations, online actions are not idempotent. Never retry
    // them automatically after an ambiguous failure. Refresh to reconcile first.
    func online(list: Int? = nil, _ action: (API) async throws -> Void) async -> Bool {
        guard let account, !busy, data.pending.isEmpty else { return false }
        busy = true
        defer {
            busy = false
            if self.account != nil { scheduleRefresh() }
        }
        do {
            try await action(account.api)
            return true
        } catch {
            if case APIError.unavailable = error, let list {
                do { try commit { $0.remove(list) } } catch { message = error.localizedDescription }
            }
            failed(error)
            if error is URLError { message = "Could not confirm this change. Refresh before trying again." }
            return false
        }
    }

    func manage(_ list: Int, _ kind: String, value: String? = nil) async -> Bool {
        await online(list: list) { api in
            try await api.manage(list, kind: kind, value: value)
            if kind == "delete" { try commit { $0.remove(list) } }
        }
    }

    func savePicture(_ pixels: Data?) async {
        _ = await online { api in
            let picture = try await api.savePicture(pixels)
            self.account?.session.user.picture = picture
            try vault.write(self.account)
        }
    }
}
