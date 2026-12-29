enum ItemID: Codable, Hashable, Sendable {
    case number(Int)
    case key(String)

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if let id = try? value.decode(Int.self) {
            self = .number(id)
        } else {
            self = .key(try value.decode(String.self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var value = encoder.singleValueContainer()
        switch self {
        case .number(let id): try value.encode(id)
        case .key(let key): try value.encode(key)
        }
    }
}
