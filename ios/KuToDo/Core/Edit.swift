import Foundation

struct Edit: Codable, Equatable, Sendable {
    let key: String
    let list: Int
    let change: Change

    init(_ change: Change, in list: Int) {
        self.key = UUID().uuidString.lowercased()
        self.list = list
        self.change = change
    }
}
