public import Rule

extension Rule.Counted {
    public struct Types: Sendable {
        public var shapes: [Swift.String: Shape]
        public var protocols: [Swift.String: [Swift.String]]
        public var conformances: [Conformance]
        public var aliases: [Swift.String: (type: Swift.String, scope: Swift.String?)]

        public init(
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

    public mutating func merge(_ other: Self) {
        shapes.merge(other.shapes) { first, _ in first }
        protocols.merge(other.protocols) { first, _ in first }
        conformances += other.conformances
        aliases.merge(other.aliases) { first, _ in first }
    }
}
