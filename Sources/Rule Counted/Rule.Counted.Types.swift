public import Rule_Model

extension Rule.Counted {
    /// What a target declares about its types, read from all its files: its generic types, its protocols with
    /// the protocols each inherits, and the conformances it writes.
    public struct Types: Sendable {
        public var shapes: [Swift.String: Shape]
        /// Each protocol by its full dotted name without backticks, with the protocols it inherits as written.
        public var protocols: [Swift.String: [Swift.String]]
        public var conformances: [Conformance]
        /// Each type alias by its full dotted name without backticks, with the type it names as written and the
        /// scope it is written in (`Checkpoint.Protocol` names `_CheckpointProtocol`).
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

    /// The types of `other` added, the first shape and protocol of a name kept.
    public mutating func merge(_ other: Self) {
        shapes.merge(other.shapes) { first, _ in first }
        protocols.merge(other.protocols) { first, _ in first }
        conformances += other.conformances
        aliases.merge(other.aliases) { first, _ in first }
    }
}
