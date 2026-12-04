import Rule_Model

extension Rule.Rename {
    /// A replacement of a range of a file's UTF-8 bytes.
    struct Edit: Sendable, Hashable {
        let start: Swift.Int
        let end: Swift.Int
        let text: Swift.String
    }
}

extension Rule.Rename.Edit {
    /// The text with the edits made, from the last to the first. Edits that overlap an earlier one are dropped.
    static func applied(_ edits: [Self], to text: Swift.String) -> Swift.String {
        var bytes = [Swift.UInt8](text.utf8)
        var floor = Swift.Int.max
        for edit in edits.sorted(by: { ($0.start, $0.end) > ($1.start, $1.end) }) where edit.end <= floor {
            bytes.replaceSubrange(edit.start..<edit.end, with: edit.text.utf8)
            floor = edit.start
        }
        return Swift.String(decoding: bytes, as: Swift.UTF8.self)
    }
}
