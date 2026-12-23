#if Command
    import Rule

    extension Rule.Rename {
        struct Edit: Sendable, Hashable {
            let start: Swift.Int
            let end: Swift.Int
            let text: Swift.String
        }
    }

    extension Rule.Rename.Edit {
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
#endif
