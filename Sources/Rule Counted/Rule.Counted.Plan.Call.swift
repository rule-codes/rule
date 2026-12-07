public import Rule_Model

extension Rule.Counted.Plan {
    /// One counted call: its test's name, the expression counted, the count expected, and the values it names.
    public struct Call: Sendable, Hashable {
        public let test: Swift.String
        public let expression: Swift.String
        public let expected: Swift.Int
        public let uses: [Swift.String]
        public let declaration: Swift.String
    }
}
