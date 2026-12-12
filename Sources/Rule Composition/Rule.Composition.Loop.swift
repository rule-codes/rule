public import Package_Manager
public import Rule

extension Rule.Composition {
    public struct Loop: Swift.Sendable, Swift.Equatable {
        public var members: [Package.Name]
        public var cycle: [Package.Name]

        public init(members: [Package.Name], cycle: [Package.Name]) {
            self.members = members
            self.cycle = cycle
        }
    }
}

extension Rule.Composition.Loop {
    public var line: Swift.String {
        "\(members.count) packages: " + cycle.map { "\($0)" }.joined(separator: " → ")
    }
}

extension Rule.Composition {
    public static func loops(among members: [Member]) -> [Loop] {
        let graph = Graph(members)
        return graph.components().filter { $0.count > 1 }.map { component in
            let names = component.sorted()
            return Loop(
                members: names.map { Package.Name(_unchecked: $0) },
                cycle: graph.cycle(through: names[0], within: Swift.Set(names)).map { Package.Name(_unchecked: $0) }
            )
        }
        .sorted { "\($0.members[0])" < "\($1.members[0])" }
    }
}
