public import Institute_Model
public import JSON

extension Institute.Composition {
    /// The parts a fleet is split into so that each composition fits a machine's memory: what the fleet sweep
    /// runs, one part on each runner.
    ///
    /// A part tests some repositories of one layer group and holds every repository they depend on, with their
    /// tests off: a repository that is not a member comes by address, and the graph would hold it twice. The
    /// groups are the primitives (atoms and molecules), the standards, and the rest. Parts are filled greedily:
    /// the repository with the heaviest closure left starts a part, and the repository that adds the fewest new
    /// files joins it while the part stays within the budget, or within its first repository's closure when that
    /// alone is larger. A repository weighs its Swift files and 5 more.
    public struct Plan: Swift.Sendable, Swift.Equatable {
        public let parts: [Part]

        /// - Parameters:
        ///   - nodes: Every repository the parts may hold.
        ///   - budget: The Swift files one part may hold, its dependencies included.
        ///   - tested: The repositories to test; `nil` tests every node.
        ///   - prefix: What each part's identifier starts with: `<prefix>-1`, `<prefix>-2`, …
        public init(nodes: [Node], budget: Swift.Int, tested: Swift.Set<Swift.String>? = nil, prefix: Swift.String) {
            let ordered = nodes.sorted { $0.name < $1.name }
            var by: [Swift.String: Node] = [:]
            for node in ordered { by[node.name] = node }
            var closures: [Swift.String: Swift.Set<Swift.String>] = [:]
            for node in ordered {
                var seen: Swift.Set<Swift.String> = [node.name]
                var queue = [node.name]
                while let next = queue.popLast() {
                    for dependency in by[next]?.dependencies ?? [] where by[dependency] != nil && !seen.contains(dependency) {
                        seen.insert(dependency)
                        queue.append(dependency)
                    }
                }
                closures[node.name] = seen
            }
            func weight(_ names: some Swift.Sequence<Swift.String>) -> Swift.Int {
                names.reduce(0) { $0 + (by[$1]?.files ?? 0) + 5 }
            }
            var parts: [Part] = []
            for group in 0..<3 {
                var rest = ordered.filter { Self.group(of: $0.layer) == group && (tested?.contains($0.name) ?? true) }.map(\.name)
                while !rest.isEmpty {
                    var seed = rest[0]
                    for name in rest where weight(closures[name] ?? []) > weight(closures[seed] ?? []) { seed = name }
                    rest.removeAll { $0 == seed }
                    var chosen = [seed]
                    var set = closures[seed] ?? []
                    var total = weight(set)
                    let cap = Swift.max(budget, total)
                    while !rest.isEmpty {
                        var next = rest[0]
                        var cost = weight((closures[next] ?? []).subtracting(set))
                        for name in rest.dropFirst() {
                            let added = weight((closures[name] ?? []).subtracting(set))
                            if added < cost { (next, cost) = (name, added) }
                        }
                        guard total + cost <= cap else { break }
                        rest.removeAll { $0 == next }
                        chosen.append(next)
                        set.formUnion(closures[next] ?? [])
                        total += cost
                    }
                    parts.append(
                        .init(id: "\(prefix)-\(parts.count + 1)", tested: chosen.sorted(), members: set.sorted(), files: total)
                    )
                }
            }
            self.parts = parts
        }

        /// The layer group a repository is planned in: 0 for atoms and molecules, 1 for standards, 2 for the rest.
        static func group(of layer: Institute.Layer?) -> Swift.Int {
            switch layer {
            case .atoms, .molecules: 0
            case .standards: 1
            case .compositions, .control, nil: 2
            }
        }
    }
}

extension Institute.Composition.Plan {
    /// A repository the plan may place: its name, its layer, its Swift files and the repositories it depends on.
    public struct Node: Swift.Sendable, Swift.Equatable {
        public var name: Swift.String
        public var layer: Institute.Layer?
        public var files: Swift.Int
        public var dependencies: [Swift.String]

        public init(name: Swift.String, layer: Institute.Layer?, files: Swift.Int, dependencies: [Swift.String]) {
            self.name = name
            self.layer = layer
            self.files = files
            self.dependencies = dependencies
        }
    }

    /// One composition of the plan: the repositories it tests, every repository it holds, and the files they weigh.
    public struct Part: Swift.Sendable, Swift.Equatable {
        public var id: Swift.String
        public var tested: [Swift.String]
        public var members: [Swift.String]
        public var files: Swift.Int

        public init(id: Swift.String, tested: [Swift.String], members: [Swift.String], files: Swift.Int) {
            self.id = id
            self.tested = tested
            self.members = members
            self.files = files
        }
    }
}

extension Institute.Composition.Plan {
    /// The plan as the sweep reads it: `{"parts": [{"id", "tested", "members", "files"}, …]}`.
    public var json: JSON {
        .object([
            (
                "parts",
                .array(
                    parts.map { part in
                        .object([
                            ("id", .string(part.id)),
                            ("tested", .array(part.tested.map(JSON.string))),
                            ("members", .array(part.members.map(JSON.string))),
                            ("files", .number(part.files)),
                        ])
                    }
                )
            )
        ])
    }
}
