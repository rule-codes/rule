public import JSON
public import Rule_Composition
public import Rule_Model

extension Rule.Sweep {
    /// The groups of a daily sweep (Windows or Embedded), in which each package is built on its own, from nothing.
    ///
    /// A package whose `platforms:` names other platforms only is excepted; a package that depends on it is not,
    /// since such a dependency is declared for its platform only. Embedded applies to an atom and to a package whose
    /// metadata names Embedded (`embedded-target:`, or `embedded` in `platforms:`); every other package is excepted
    /// there (rule-codes/Issues#119), so each package has an Embedded result. A group's
    /// cost is the Swift files of each of its packages with every repository it depends on, since each builds from
    /// nothing. There are as many groups as the cost over the budget, at least one and at most `most`; the costliest
    /// package goes first, each to the lightest group.
    public struct Groups: Swift.Sendable, Swift.Equatable {
        /// The groups, `<platform>-01` and on, and a part `excepted` that holds the excepted packages.
        public let parts: [Rule.Composition.Plan.Part]
        /// Each excepted package, by name, with why.
        public let excepted: [Exception]

        /// - Parameters:
        ///   - nodes: The graph of the fleet.
        ///   - platform: `windows` or `embedded`.
        ///   - budget: The Swift files one group may build.
        ///   - most: The most groups.
        ///   - tested: The packages to build; `nil` builds every one.
        public init(
            nodes: [Rule.Composition.Plan.Node],
            platform: Swift.String,
            budget: Swift.Int,
            most: Swift.Int,
            tested: Swift.Set<Swift.String>? = nil
        ) {
            var by: [Swift.String: Rule.Composition.Plan.Node] = [:]
            for node in nodes { by[node.name] = node }
            func closure(_ name: Swift.String) -> Swift.Set<Swift.String> {
                var found: Swift.Set<Swift.String> = [name]
                var queue = [name]
                while let next = queue.popLast() {
                    for dependency in by[next]?.dependencies ?? [] where !found.contains(dependency) {
                        found.insert(dependency)
                        queue.append(dependency)
                    }
                }
                return found
            }
            let candidates =
                nodes
                .filter { tested?.contains($0.name) ?? true }
                .map { node in
                    let closure = closure(node.name)
                    return (node: node, closure: closure, cost: closure.reduce(0) { $0 + (by[$1]?.files ?? 0) })
                }
            let built = candidates.filter { Self.applies($0.node, on: platform) }.sorted {
                $0.cost != $1.cost ? $0.cost > $1.cost : $0.node.name < $1.node.name
            }
            let out = candidates.filter { !Self.applies($0.node, on: platform) }
            let total = built.reduce(0) { $0 + $1.cost }
            let count = Swift.min(Swift.max((total + budget - 1) / Swift.max(budget, 1), 1), Swift.max(most, 1))
            var groups = Swift.Array(repeating: (tested: [Swift.String](), members: Swift.Set<Swift.String>(), files: 0), count: count)
            for package in built {
                var lightest = 0
                for index in groups.indices where groups[index].files < groups[lightest].files { lightest = index }
                groups[lightest].tested.append(package.node.name)
                groups[lightest].members.formUnion(package.closure)
                groups[lightest].files += package.cost
            }
            var parts: [Rule.Composition.Plan.Part] = []
            for group in groups where !group.tested.isEmpty {
                let number = parts.count + 1
                parts.append(
                    .init(
                        id: "\(platform)-\(number < 10 ? "0" : "")\(number)",
                        tested: group.tested.sorted(),
                        members: group.members.sorted(),
                        files: group.files
                    )
                )
            }
            if !out.isEmpty {
                parts.append(.init(id: "excepted", tested: out.map(\.node.name).sorted(), members: [], files: 0))
            }
            self.parts = parts
            self.excepted = out.map { package in
                .init(
                    name: package.node.name,
                    detail: package.node.runs(on: platform)
                        ? "Embedded applies to the atoms and to a package whose .github/metadata.yaml names it; this one is of the \(package.node.layer?.name ?? "no") layer and names it nowhere"
                        : "its .github/metadata.yaml names platforms without \(platform): \(package.node.platforms.joined(separator: ", "))"
                )
            }
        }
    }
}

extension Rule.Sweep.Groups {
    /// A package a daily sweep does not build, and why.
    public struct Exception: Swift.Sendable, Swift.Equatable {
        public var name: Swift.String
        public var detail: Swift.String

        public init(name: Swift.String, detail: Swift.String) {
            self.name = name
            self.detail = detail
        }
    }

    /// The groups as the sweep's `plan.json` holds them: `{"parts": [...], "excepted": [{"name", "detail"}]}`.
    public var json: JSON {
        .object([
            ("parts", .array(parts.map(\.json))),
            ("excepted", .array(excepted.map { .object([("name", .string($0.name)), ("detail", .string($0.detail))]) })),
        ])
    }
}

extension Rule.Sweep.Groups {

    /// Whether a daily sweep on `platform` builds the package: its platforms allow it, and on Embedded it is an
    /// atom or its metadata names an Embedded target or Embedded among its platforms.
    static func applies(_ node: Rule.Composition.Plan.Node, on platform: Swift.String) -> Swift.Bool {
        guard node.runs(on: platform) else { return false }
        guard platform == "embedded" else { return true }
        return node.layer == .atoms || !node.target.isEmpty || node.platforms.contains("embedded")
    }
}
