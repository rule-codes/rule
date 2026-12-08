public import JSON
public import Rule

extension Rule.Sweep.Choice {
    /// The hop counts a sweep owes: a count is owed for a repository whose key is not the key of its last count. A key
    /// is the toolchain, the repository's head and a digest of the heads of everything it depends on, so a count is
    /// made again when the repository moved, when one of its dependencies moved (their generic and inlinable code is
    /// compiled into its objects), or when the toolchain changed.
    public struct Hops: Swift.Sendable, Swift.Equatable {
        /// The repositories owed a count, in the order of the names given.
        public let owed: [Swift.String]
        /// The key of every repository given, by name.
        public let keys: [Swift.String: Swift.String]

        /// - Parameters:
        ///   - heads: The heads the sweep read, by name.
        ///   - names: The repositories that may be counted, in order (the graph's).
        ///   - dependencies: The repositories each depends on directly, by name.
        ///   - state: The platform's state after the last sweep; `hops` is read.
        ///   - toolchain: The toolchain the count builds with, such as `Xcode 27.2`.
        ///   - only: The repositories to count; empty is every one, each counted again.
        public init(
            heads: [Swift.String: Swift.String],
            names: [Swift.String],
            dependencies: [Swift.String: [Swift.String]],
            state: JSON,
            toolchain: Swift.String,
            only: [Swift.String] = []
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
            var counted: [Swift.String: Swift.String] = [:]
            if only.isEmpty {
                for (name, value) in state["hops"].object ?? [] { counted[name] = Swift.String(value) }
            }
            self.owed = names.filter { (only.isEmpty || only.contains($0)) && counted[$0] != keys[$0] }
            self.keys = keys
        }
    }
}

extension Rule.Sweep.Choice.Hops {
    /// The owed repositories in shards, and the key of each, as the sweep's `hops.json` holds them:
    /// `{"shards": [[names]], "keys": {name: key}}`.
    public var json: JSON {
        .object([
            ("shards", .array(Rule.Sweep.Choice.shards(owed).map { .array($0.map(JSON.string)) })),
            ("keys", .object(owed.map { ($0, .string(keys[$0] ?? "")) })),
        ])
    }

    /// The 64-bit FNV-1a digest of `text`, in hexadecimal: short and the same on every machine.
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
