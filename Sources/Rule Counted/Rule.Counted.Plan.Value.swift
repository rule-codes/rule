public import Rule

extension Rule.Counted.Plan {
    public struct Value: Sendable, Hashable {
        public let name: Swift.String
        public let type: Swift.String
        public let expression: Swift.String
        public let uses: [Swift.String]
    }
}
