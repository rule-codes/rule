#if Command
    internal import Rule

    extension Rule.Counted.Plan {
        package struct Call: Sendable, Hashable {
            package let test: Swift.String
            package let expression: Swift.String
            package let expected: Swift.Int
            package let uses: [Swift.String]
            package let declaration: Swift.String
            package let setup: [Swift.String]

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
#endif
