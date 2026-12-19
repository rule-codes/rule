package import JSON
internal import Rule

extension Rule.Sweep {
    package struct Choice: Swift.Sendable, Swift.Equatable {
        package let moved: Swift.Bool
        package let owed: [Swift.String]
        package let shards: [[Swift.String]]

        package init(
            heads: [Swift.String: Swift.String],
            names: [Swift.String],
            state: JSON,
            linter: Swift.String,
            same: [Swift.String] = [],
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
                (only.isEmpty || only.contains(name))
                    && !([linter] + same).contains { linted[name] == "\(heads[name] ?? "") \($0)" }
            }
            self.owed = owed
            self.shards = Self.shards(owed)
        }
    }
}

extension Rule.Sweep.Choice {

    package static func shards(_ names: [Swift.String]) -> [[Swift.String]] {
        let count = Swift.min((names.count + 24) / 25, 24)
        return (0..<count).map { shard in names.enumerated().filter { $0.offset % count == shard }.map(\.element) }
    }

    package var json: JSON {
        .object([("shards", .array(shards.map { .array($0.map(JSON.string)) }))])
    }
}
