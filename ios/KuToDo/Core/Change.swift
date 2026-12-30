enum Change: Codable, Equatable, Sendable {
    case add(String)
    case step(ItemID, String)
    case done(ItemID, Bool)
    case dueDate(ItemID, String?)
    case starred(ItemID, Bool)
    case assign(ItemID, String)
    case note(ItemID, base: String, text: String)
    case transfer(ItemID, destination: Int, copy: Bool, note: String, steps: [ItemID])
    case delete(ItemID, steps: [ItemID])
    case order(target: Int, after: Bool)
}
