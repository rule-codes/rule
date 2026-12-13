package import Rule

extension Rule.Counted {
    package struct Types: Sendable {
        package var shapes: [Swift.String: Shape]
        package var protocols: [Swift.String: [Swift.String]]
        package var conformances: [Conformance]
        package var aliases: [Swift.String: (type: Swift.String, scope: Swift.String?)]

        package init(
            shapes: [Swift.String: Shape] = [:],
            protocols: [Swift.String: [Swift.String]] = [:],
            conformances: [Conformance] = [],
            aliases: [Swift.String: (type: Swift.String, scope: Swift.String?)] = [:]
        ) {
            self.shapes = shapes
            self.protocols = protocols
            self.conformances = conformances
            self.aliases = aliases
        }
    }
}

extension Rule.Counted.Types {

    package mutating func merge(_ other: Self) {
        shapes.merge(other.shapes) { first, _ in first }
        protocols.merge(other.protocols) { first, _ in first }
        conformances += other.conformances
        aliases.merge(other.aliases) { first, _ in first }
    }
}
