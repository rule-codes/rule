#if Command
    import Product_Macro
    package import Rule

    extension Rule.Index {
        @Memberwise
        package struct Record: Hashable, Sendable {
            package let occurrences: [Occurrence]
        }
    }

    extension Rule.Index.Record {
        package init(parsing bytes: [Swift.UInt8]) throws(Rule.Index.Error) {
            var symbols: [Rule.Index.Symbol] = []
            var occurrences: [Rule.Index.Occurrence] = []
            for entry in try Rule.Index.Entry.entries(of: bytes, signature: "R") {
                let values = entry.values
                switch (entry.block, entry.code) {
                case (9, 1):
                    guard values.count >= 8 else { throw .malformed }
                    let name = Swift.Int(clamping: values[6])
                    let identifier = Swift.Int(clamping: values[7])
                    let blob = entry.blob
                    guard name <= blob.count, identifier <= blob.count - name else { throw .malformed }
                    symbols.append(
                        .init(
                            kind: .init(code: values[0]),
                            name: Swift.String(decoding: blob.prefix(name), as: Swift.UTF8.self),
                            identifier: Swift.String(decoding: blob.dropFirst(name).prefix(identifier), as: Swift.UTF8.self)
                        )
                    )

                case (11, 3):
                    guard values.count >= 5, (values.count - 5).isMultiple(of: 2) else { throw .malformed }
                    var relations: [Rule.Index.Relation] = []
                    for index in stride(from: 5, to: values.count, by: 2) {
                        relations.append(.init(roles: .init(rawValue: values[index]), symbol: try Self.symbol(values[index + 1], in: symbols)))
                    }
                    occurrences.append(
                        .init(
                            symbol: try Self.symbol(values[0], in: symbols),
                            roles: .init(rawValue: values[1]),
                            line: Swift.Int(clamping: values[2]),
                            relations: relations
                        )
                    )

                default: continue
                }
            }
            self.init(occurrences: occurrences)
        }

        static func symbol(_ number: Swift.UInt64, in symbols: [Rule.Index.Symbol]) throws(Rule.Index.Error) -> Rule.Index.Symbol {
            guard number >= 1, number <= Swift.UInt64(symbols.count) else { throw .malformed }
            return symbols[Swift.Int(number) - 1]
        }
    }
#endif
