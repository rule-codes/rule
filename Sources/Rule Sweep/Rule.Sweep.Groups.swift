#if Command
    package import JSON
    package import Rule
    package import Rule_Composition

    extension Rule.Sweep {
        package struct Groups: Swift.Sendable, Swift.Equatable {
            package let parts: [Rule.Composition.Plan.Part]
            package let excepted: [Exception]

            package init(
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
                            id: "\(platform.contains(",") ? "devices" : platform)-\(number < 10 ? "0" : "")\(number)",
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
                        detail: Self.runs(package.node, on: platform)
                            ? "Embedded applies to the atoms and to a package whose inventory row names it; this one has class \(package.node.kind?.name ?? "none") and names it nowhere"
                            : Self.left(out: platform, by: package.node.platforms)
                    )
                }
            }
        }
    }

    extension Rule.Sweep.Groups {
        package var json: JSON { json(parts: parts) }

        package func json(parts: [Rule.Composition.Plan.Part]) -> JSON {
            .object([
                ("parts", .array(parts.map(\.json))),
                ("excepted", .array(excepted.map { .object([("name", .string($0.name)), ("detail", .string($0.detail))]) })),
            ])
        }
    }

    extension Rule.Sweep.Groups {
        package static func left(out platform: Swift.String, by platforms: [Swift.String]) -> Swift.String {
            "its inventory row names platforms without \(platform): \(platforms.joined(separator: ", "))"
        }

        static func runs(_ node: Rule.Composition.Plan.Node, on platform: Swift.String) -> Swift.Bool {
            if platform == Rule.Sweep.defaults { return node.runs(on: "linux") }
            let devices = Rule.Sweep.Device.named(platform)
            return devices.isEmpty ? node.runs(on: platform) : devices.contains { $0.admits(node.platforms) }
        }

        static func applies(_ node: Rule.Composition.Plan.Node, on platform: Swift.String) -> Swift.Bool {
            guard runs(node, on: platform) else { return false }
            guard platform == "embedded" else { return true }
            return node.kind == .atom || !node.target.isEmpty || node.platforms.contains("embedded")
        }
    }
#endif
