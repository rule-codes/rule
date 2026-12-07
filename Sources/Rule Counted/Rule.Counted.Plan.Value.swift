public import Rule_Model

extension Rule.Counted.Plan {
    /// A `static let` of the suite: a value a call takes or is made on.
    public struct Value: Sendable, Hashable {
        public let name: Swift.String
        public let type: Swift.String
        public let expression: Swift.String
        /// The values its expression names.
        public let uses: [Swift.String]
    }
}
