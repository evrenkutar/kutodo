import Foundation

// The disk representation is typed. Only the HTTP boundary uses heterogeneous arrays.
struct WireEdit: Encodable, Sendable {
    let edit: Edit

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(edit.key, forKey: .key)
        try fields.encodeIfPresent(edit.occurredAt, forKey: .occurred_at)

        func write(_ kind: String, _ id: ItemID?, _ value: some Encodable) throws {
            try fields.encode(kind, forKey: .kind)
            try fields.encodeIfPresent(id, forKey: .id)
            try fields.encode(value, forKey: .value)
        }

        switch edit.change {
        case .add(let title): try write("add", nil, title)
        case .step(let id, let title): try write("step", id, title)
        case .done(let id, let flag): try write("done", id, flag)
        case .dueDate(let id, let date): try write("set_due_date", id, date ?? "")
        case .starred(let id, let flag): try write("starred", id, flag)
        case .assign(let id, let name): try write("assign", id, name)
        case .note(let id, let base, let text):
            try write("note", id, text)
            try fields.encode(base, forKey: .base)
        case .transfer(let id, let destination, let copy, let note, let steps):
            try write(copy ? "clone" : "move", id, destination)
            var base = fields.nestedUnkeyedContainer(forKey: .base)
            try base.encode(note)
            try base.encode(steps)
        case .delete(let id, let steps): try write("delete", id, steps)
        case .order(let target, let after):
            try fields.encode("list_order", forKey: .kind)
            try fields.encode(edit.list, forKey: .id)
            var value = fields.nestedUnkeyedContainer(forKey: .value)
            try value.encode(target)
            try value.encode(after ? "after" : "before")
        }
    }

    private enum CodingKeys: CodingKey { case key, kind, id, base, value, occurred_at }

    static func body(_ edits: [Edit]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(["operations": edits.map(WireEdit.init)])
    }
}
