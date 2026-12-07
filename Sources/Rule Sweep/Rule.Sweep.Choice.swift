public import JSON
public import Rule_Model

extension Rule.Sweep {
    /// What a sweep owes, from the heads it read and the state its platform kept after the last sweep: whether a
    /// head moved, and which repositories are owed a lint, in shards.
    ///
    /// A lint is owed for a repository whose head, or rule's head, is not the commit its last lint read, so a change
    /// to the linter lints the whole fleet again without a relint.
    public struct Choice: Swift.Sendable, Swift.Equatable {
        /// Whether a head differs from the heads the state kept.
        public let moved: Swift.Bool
        /// The repositories owed a lint, in the order of the names given.
        public let owed: [Swift.String]
        /// The owed repositories in at most 24 shards of about 25, the n-th name in shard n modulo the count.
        public let shards: [[Swift.String]]

        /// - Parameters:
        ///   - heads: The heads the sweep read, by name.
        ///   - names: The repositories that may be linted, in order (the graph's).
        ///   - state: The platform's state after the last sweep; `heads` and `lint` are read.
        ///   - linter: The commit of rule the lint runs.
        ///   - only: The repositories to lint; empty is every one.
        ///   - relint: Lint every repository, also one whose head was linted.
        public init(
            heads: [Swift.String: Swift.String],
            names: [Swift.String],
            state: JSON,
            linter: Swift.String,
            only: [Swift.String] = [],
            relint: Swift.Bool = false
        ) {
            var kept: [Swift.String: Swift.String] = [:]
            for (name, sha) in state["heads"].object ?? [] { kept[name] = Swift.String(sha) }
            self.moved = kept != heads
            var linted: [Swift.String: Swift.String] = [:]
            if !relint && only.isEmpty {
                for (name, value) in state["lint"].object ?? [] { linted[name] = Swift.String(value) }
            }
            let owed = names.filter { name in
                (only.isEmpty || only.contains(name)) && linted[name] != "\(heads[name] ?? "") \(linter)"
            }
            self.owed = owed
            self.shards = Self.shards(owed)
        }

        /// `names` in at most 24 shards of about 25, the n-th name in shard n modulo the count.
        public static func shards(_ names: [Swift.String]) -> [[Swift.String]] {
            let count = Swift.min((names.count + 24) / 25, 24)
            return (0..<count).map { shard in names.enumerated().filter { $0.offset % count == shard }.map(\.element) }
        }

        /// The shards as the sweep's `lint.json` holds them: `{"shards": [[names]]}`.
        public var json: JSON {
            .object([("shards", .array(shards.map { .array($0.map(JSON.string)) }))])
        }
    }
}
