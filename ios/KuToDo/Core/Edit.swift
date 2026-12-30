import Foundation

struct Edit: Codable, Equatable, Sendable {
    let key: String
    let list: Int
    let change: Change
    let occurredAt: Int?

    init(_ change: Change, in list: Int) {
        self.key = UUID().uuidString.lowercased()
        self.list = list
        self.change = change
        switch change {
        case .add, .step, .done: occurredAt = Int(Date.now.timeIntervalSince1970)
        default: occurredAt = nil
        }
    }
}
