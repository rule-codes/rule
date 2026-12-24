#if Command
    package import JSON
    internal import Rule

    extension Rule.Sweep.Choice {
        package struct Count: Swift.Sendable, Swift.Equatable {
            package let owed: [Swift.String]
            package let keys: [Swift.String: Swift.String]

            package init(
                heads: [Swift.String: Swift.String],
                names: [Swift.String],
                dependencies: [Swift.String: [Swift.String]],
                state: JSON,
                toolchain: Swift.String,
                only: [Swift.String] = [],
                under kinds: [Swift.String] = ["hops"]
            ) {
                var keys: [Swift.String: Swift.String] = [:]
                for name in names {
                    var reached: Swift.Set<Swift.String> = []
                    var next = dependencies[name] ?? []
                    while let each = next.popLast() {
                        guard each != name, reached.insert(each).inserted else { continue }
                        next += dependencies[each] ?? []
                    }
                    let below = reached.sorted().map { "\($0)@\(heads[$0] ?? "")" }.joined(separator: " ")
                    keys[name] = "\(toolchain) \(heads[name] ?? "") \(Self.digest(below))"
                }
                var counted: [Swift.String: [Swift.String: Swift.String]] = [:]
                if only.isEmpty {
                    for kind in kinds {
                        for (name, value) in state[kind].object ?? [] { counted[kind, default: [:]][name] = Swift.String(value) }
                    }
                }
                self.owed = names.filter { name in
                    (only.isEmpty || only.contains(name)) && kinds.contains { counted[$0]?[name] != keys[name] }
                }
                self.keys = keys
            }
        }
    }

    extension Rule.Sweep.Choice.Count {
        package var json: JSON {
            .object([
                ("shards", .array(Rule.Sweep.Choice.shards(owed).map { .array($0.map(JSON.string)) })),
                ("keys", .object(owed.map { ($0, .string(keys[$0] ?? "")) })),
            ])
        }

        static func digest(_ text: Swift.String) -> Swift.String {
            var hash: Swift.UInt64 = 0xcbf2_9ce4_8422_2325
            for byte in text.utf8 {
                hash ^= Swift.UInt64(byte)
                hash = hash &* 0x0000_0100_0000_01b3
            }
            let hex = Swift.String(hash, radix: 16)
            return Swift.String(repeating: "0", count: 16 - hex.count) + hex
        }
    }
#endif
