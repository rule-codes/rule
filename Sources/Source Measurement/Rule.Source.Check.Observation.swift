internal import JSON_Macros

extension Rule.Source.Check {
    @Coded
    package struct Observation: Hashable, Sendable {
        package let file: Swift.String
        package let rule: ID
        package let applicable: Swift.Bool
        package let coverage: Coverage

        package init(
            file: Swift.String,
            rule: ID,
            applicable: Swift.Bool,
            coverage: Coverage
        ) {
            self.file = file
            self.rule = rule
            self.applicable = applicable
            self.coverage = coverage
        }
    }
}
