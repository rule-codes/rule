public import Rule

extension Rule.Counted.Plan {
    public struct Call: Sendable, Hashable {
        public let test: Swift.String
        public let expression: Swift.String
        public let expected: Swift.Int
        public let uses: [Swift.String]
        public let declaration: Swift.String
        public let setup: [Swift.String]

        init(test: Swift.String, expression: Swift.String, expected: Swift.Int, uses: [Swift.String], declaration: Swift.String, setup: [Swift.String] = []) {
            self.test = test
            self.expression = expression
            self.expected = expected
            self.uses = uses
            self.declaration = declaration
            self.setup = setup
        }
    }
}
