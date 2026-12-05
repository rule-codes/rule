public import Rule_Model
public import Package_Manager

extension Rule.Composition {
    /// Members that reach each other through their dependencies: a strongly connected component of the package
    /// graph with more than one member.
    ///
    /// A package depends on a package when its manifest names it, whichever targets use it, so a dependency that
    /// only a test target uses closes a loop as well. SwiftPM 6.4 resolves such a loop and builds it when its
    /// targets do not loop; when they do, it links the package under test twice. A loop has no bottom-up order,
    /// so a fleet with one can be neither tagged nor built layer by layer.
    public struct Loop: Swift.Sendable, Swift.Equatable {
        /// The members of the loop, in the order of their names.
        public var members: [Package.Name]
        /// One way round the loop: a member, each member it depends on next, and the first member again. It is
        /// one of the shortest ways round that start at the loop's first member.
        public var cycle: [Package.Name]

        public init(members: [Package.Name], cycle: [Package.Name]) {
            self.members = members
            self.cycle = cycle
        }
    }
}

extension Rule.Composition.Loop {
    /// The loop on one line: its number of members and one way round it.
    public var line: Swift.String {
        "\(members.count) packages: " + cycle.map { "\($0)" }.joined(separator: " → ")
    }
}

extension Rule.Composition {
    /// Every loop among the members, in the order of their first members' names. A member's dependencies on
    /// packages that are not members are not followed.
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
