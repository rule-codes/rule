#if Command
    package import Path
    import Product_Macro
    package import Rule

    extension Rule.Index {
        @Memberwise
        package struct Unit: Hashable, Sendable {
            package let module: Swift.String
            package let file: Path::Path?
            package let isDebug: Swift.Bool
            package let records: [Source]
        }
    }

    extension Rule.Index.Unit {
        package init(parsing bytes: [Swift.UInt8]) throws(Rule.Index.Error) {
            let entries = try Rule.Index.Entry.entries(of: bytes, signature: "U")
            guard let info = entries.first(where: { $0.block == 9 && $0.code == 1 }), info.values.count >= 13,
                let buffer = entries.first(where: { $0.block == 12 && $0.code == 5 })?.blob
            else { throw .malformed }
            let paths = entries.filter { $0.block == 12 && $0.code == 4 }.map(\.values)

            func text(_ offset: Swift.UInt64, _ count: Swift.UInt64) throws(Rule.Index.Error) -> Swift.String {
                let offset = Swift.Int(clamping: offset)
                let count = Swift.Int(clamping: count)
                guard offset <= buffer.count, count <= buffer.count - offset else { throw .malformed }
                return Swift.String(decoding: buffer.dropFirst(offset).prefix(count), as: Swift.UTF8.self)
            }

            func path(_ number: Swift.UInt64) throws(Rule.Index.Error) -> Swift.String {
                guard number > 0 else { return "" }
                guard number <= Swift.UInt64(paths.count) else { throw .malformed }
                let path = paths[Swift.Int(number) - 1]
                guard path.count >= 5 else { throw .malformed }
                let directory = try text(path[1], path[2])
                let name = try text(path[3], path[4])
                let base = path[0] == 1 ? try text(info.values[1], info.values[2]) : ""
                return [base, directory, name].filter { !$0.isEmpty }.joined(separator: "/")
            }

            var records: [Source] = []
            for entry in entries where entry.block == 10 && entry.code == 2 {
                guard entry.values.count >= 3 else { throw .malformed }
                guard entry.values[0] == 1 else { continue }
                records.append(.init(file: Path::Path(checking: try path(entry.values[2])), record: Swift.String(decoding: entry.blob, as: Swift.UTF8.self)))
            }
            self.init(
                module: Swift.String(decoding: info.blob.prefix(Swift.Int(clamping: info.values[10])), as: Swift.UTF8.self),
                file: Path::Path(checking: try path(info.values[7])),
                isDebug: info.values[8] == 1,
                records: records
            )
        }
    }
#endif
