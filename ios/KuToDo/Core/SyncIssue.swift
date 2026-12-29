struct SyncIssue: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let message: String
    let draft: String?
    let list: Int
    let task: ItemID?

    init(_ edit: Edit, message: String) {
        id = edit.key
        self.message = message
        list = edit.list
        if case .note(let item, _, let text) = edit.change {
            task = item
            draft = text
        } else {
            task = nil
            draft = nil
        }
    }
}
