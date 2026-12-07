public import JSON
public import Rule_Model

extension Rule.Composition {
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

        /// The plan of these parts.
        public init(parts: [Part]) {
            self.parts = parts
        }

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
    }
}

extension Rule.Composition.Plan {
    /// A repository the plan may place: its name, its layer, its Swift files and the repositories it depends on;
    /// for a sweep also its commit, the platforms its `.github/metadata.yaml` names with `platforms:` (none is
    /// every platform) and the target it names with `embedded-target:`.
    public struct Node: Swift.Sendable, Swift.Equatable {
        public var name: Swift.String
        public var layer: Rule.Layer?
        public var files: Swift.Int
        public var dependencies: [Swift.String]
        public var sha: Swift.String
        public var platforms: [Swift.String]
        public var target: Swift.String

        public init(
            name: Swift.String,
            layer: Rule.Layer?,
            files: Swift.Int,
            dependencies: [Swift.String],
            sha: Swift.String = "",
            platforms: [Swift.String] = [],
            target: Swift.String = ""
        ) {
            self.name = name
            self.layer = layer
            self.files = files
            self.dependencies = dependencies
            self.sha = sha
            self.platforms = platforms
            self.target = target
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

extension Rule.Composition.Plan {
    /// The plan as the sweep reads it: `{"parts": [{"id", "tested", "members", "files"}, …]}`.
    public var json: JSON {
        .object([("parts", .array(parts.map(\.json)))])
    }

    /// The plan a sweep's `plan.json` holds; its other members are not read.
    public init(json: JSON) {
        self.init(parts: (json["parts"].array ?? []).map(Part.init(json:)))
    }
}

extension Rule.Composition.Plan.Node {
    /// Whether the repository is built and tested on `platform`: its `platforms:` names none, or names it.
    public func runs(on platform: Swift.String) -> Swift.Bool {
        platforms.isEmpty || platforms.contains(platform)
    }

    /// The node as a sweep's `graph.json` holds it: `name`, `sha`, `layer`, `platforms` (separated by commas, empty
    /// for every platform), `target`, `files` and `deps`.
    public var json: JSON {
        .object([
            ("name", .string(name)),
            ("sha", .string(sha)),
            ("layer", .string(layer?.name ?? "")),
            ("platforms", .string(platforms.joined(separator: ","))),
            ("target", .string(target)),
            ("files", .number(files)),
            ("deps", .array(dependencies.map(JSON.string))),
        ])
    }

    /// The node a line of `graph.json` describes.
    public init(json: JSON) {
        self.init(
            name: Swift.String(json["name"]),
            layer: Rule.Layer(name: Swift.String(json["layer"])),
            files: Swift.Int(json["files"]) ?? 0,
            dependencies: (json["deps"].array ?? []).map { Swift.String($0) },
            sha: Swift.String(json["sha"]),
            platforms: Self.platforms(Swift.String(json["platforms"])),
            target: Swift.String(json["target"])
        )
    }

    /// The platforms a `platforms:` value names: the names between its commas, without spaces or quotes.
    public static func platforms(_ value: Swift.String) -> [Swift.String] {
        value.split(separator: ",").map { name in
            Swift.String(name.filter { $0 != " " && $0 != "\"" && $0 != "'" })
        }.filter { !$0.isEmpty }
    }
}

extension Rule.Composition.Plan.Part {
    /// The part as the sweep's `plan.json` holds it.
    public var json: JSON {
        .object([
            ("id", .string(id)),
            ("tested", .array(tested.map(JSON.string))),
            ("members", .array(members.map(JSON.string))),
            ("files", .number(files)),
        ])
    }

    /// The part a member of the plan's `parts` describes.
    public init(json: JSON) {
        self.init(
            id: Swift.String(json["id"]),
            tested: (json["tested"].array ?? []).map { Swift.String($0) },
            members: (json["members"].array ?? []).map { Swift.String($0) },
            files: Swift.Int(json["files"]) ?? 0
        )
    }
}

extension Rule.Composition.Plan {

    /// The layer group a repository is planned in: 0 for atoms and molecules, 1 for standards, 2 for the rest.
    static func group(of layer: Rule.Layer?) -> Swift.Int {
        switch layer {
        case .atoms, .molecules: 0
        case .standards: 1
        case .compositions, .control, nil: 2
        }
    }
}
