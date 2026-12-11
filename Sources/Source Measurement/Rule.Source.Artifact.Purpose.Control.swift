internal import JSON_Macros

extension Rule.Source.Artifact.Purpose {
    @Coded
    public struct Control: Hashable, Sendable {
        public let identity: Swift.String
        public let predicate: Rule::Rule.Source.Check.ID
        public let expectation: Expectation

        public init(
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
