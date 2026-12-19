internal import Rule

extension Rule.Counted.Plan.Growth {
    package struct Written: Sendable, Hashable {
        package let expression: Swift.String
        package let uses: [Swift.String]
        package let setup: [Swift.String]

        package init(expression: Swift.String, uses: [Swift.String], setup: [Swift.String]) {
            self.expression = expression
            self.uses = uses
            self.setup = setup
        }
    }
}
