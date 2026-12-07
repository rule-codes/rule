public import Rule_Model

extension Rule.Counted {
    /// What a target declares about its types, read from all its files: its generic types, its protocols with
    /// the protocols each inherits, and the conformances it writes.
    public struct Types: Sendable, Hashable {
        public var shapes: [Swift.String: Shape]
        /// Each protocol by its full dotted name without backticks, with the protocols it inherits as written.
        public var protocols: [Swift.String: [Swift.String]]
        public var conformances: [Conformance]

        public init(shapes: [Swift.String: Shape] = [:], protocols: [Swift.String: [Swift.String]] = [:], conformances: [Conformance] = []) {
            self.shapes = shapes
            self.protocols = protocols
            self.conformances = conformances
        }

        /// The types of `other` added, the first shape and protocol of a name kept.
        public mutating func merge(_ other: Self) {
            shapes.merge(other.shapes) { first, _ in first }
            protocols.merge(other.protocols) { first, _ in first }
            conformances += other.conformances
        }
    }
}
