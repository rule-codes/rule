internal import JSON_Macros

extension Rule.Source.Artifact.Purpose {
    @Coded
    package struct Control: Hashable, Sendable {
        package let identity: Swift.String
        package let predicate: Rule::Rule.Source.Check.ID
        package let expectation: Expectation

        package init(
            identity: Swift.String,
            predicate: Rule::Rule.Source.Check.ID,
            expectation: Expectation
        ) {
            self.identity = identity
            self.predicate = predicate
            self.expectation = expectation
        }
    }
}
