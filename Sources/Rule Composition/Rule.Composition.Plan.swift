public import JSON
public import Rule

extension Rule.Composition {
    public struct Plan: Swift.Sendable, Swift.Equatable {
        public let parts: [Part]

        public init(parts: [Part]) {
            self.parts = parts
        }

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
                var rest = ordered.filter { Self.group(of: $0.kind) == group && (tested?.contains($0.name) ?? true) }.map(\.name)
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
    public struct Node: Swift.Sendable, Swift.Equatable {
        public var name: Swift.String
        public var kind: Rule.Kind?
        public var files: Swift.Int
        public var dependencies: [Swift.String]
        public var sha: Swift.String
        public var platforms: [Swift.String]
        public var target: Swift.String

        public init(
            name: Swift.String,
            kind: Rule.Kind?,
            files: Swift.Int,
            dependencies: [Swift.String],
            sha: Swift.String = "",
            platforms: [Swift.String] = [],
            target: Swift.String = ""
        ) {
            self.name = name
            self.kind = kind
            self.files = files
            self.dependencies = dependencies
            self.sha = sha
            self.platforms = platforms
            self.target = target
        }
    }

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
    public var json: JSON {
        .object([("parts", .array(parts.map(\.json)))])
    }

    public init(json: JSON) {
        self.init(parts: (json["parts"].array ?? []).map(Part.init(json:)))
    }
}

extension Rule.Composition.Plan.Node {
    public func runs(on platform: Swift.String) -> Swift.Bool {
        platforms.isEmpty || platforms.contains(platform)
    }

    public var json: JSON {
        .object([
            ("name", .string(name)),
            ("sha", .string(sha)),
            ("class", .string(kind?.name ?? "")),
            ("platforms", .string(platforms.joined(separator: ","))),
            ("target", .string(target)),
            ("files", .number(files)),
            ("deps", .array(dependencies.map(JSON.string))),
        ])
    }

    public init(json: JSON) {
        self.init(
            name: Swift.String(json["name"]),
            kind: Rule.Kind(name: Swift.String(json["class"])),
            files: Swift.Int(json["files"]) ?? 0,
            dependencies: (json["deps"].array ?? []).map { Swift.String($0) },
            sha: Swift.String(json["sha"]),
            platforms: Self.platforms(Swift.String(json["platforms"])),
            target: Swift.String(json["target"])
        )
    }

    public static func platforms(_ value: Swift.String) -> [Swift.String] {
        value.split(separator: ",").map { name in
            Swift.String(name.filter { $0 != " " && $0 != "\"" && $0 != "'" })
        }.filter { !$0.isEmpty }
    }
}

extension Rule.Composition.Plan.Part {
    public var json: JSON {
        .object([
            ("id", .string(id)),
            ("tested", .array(tested.map(JSON.string))),
            ("members", .array(members.map(JSON.string))),
            ("files", .number(files)),
        ])
    }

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

    static func group(of kind: Rule.Kind?) -> Swift.Int {
        switch kind {
        case .atom, .extensions: 0
        case .standard: 1
        case .composition, .control, nil: 2
        }
    }
}
