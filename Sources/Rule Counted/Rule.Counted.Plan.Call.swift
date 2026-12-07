public import Rule_Model

extension Rule.Counted.Plan {
    /// One counted call: its test's name, the expression counted, the count expected, the values it names, and the
    /// lines its test runs before the count: a variable copy for a mutating call or an `inout` argument, made once,
    /// so the warm-up call makes any copy-on-write copy and the counted call does not.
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
