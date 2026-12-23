#if Command
    internal import Rule

    extension Rule.Index {
        struct Entry {
            let block: Swift.UInt64
            let code: Swift.UInt64
            let values: [Swift.UInt64]
            let blob: Swift.ArraySlice<Swift.UInt8>
        }
    }

    extension Rule.Index.Entry {
        static func entries(of bytes: [Swift.UInt8], signature: Swift.Character) throws(Rule.Index.Error) -> [Self] {
            if bytes.starts(with: "CIDX".utf8) { throw .compressed }
            guard bytes.starts(with: "IDX\(signature)".utf8) else { throw .signature }
            var reader = Rule.Index.Bitstream(bytes)
            try reader.read()
            for entry in reader.entries where entry.block == 8 && entry.code == 0 {
                guard entry.values.first == 5 else { throw .version(entry.values.first ?? 0) }
            }
            return reader.entries
        }
    }
#endif
