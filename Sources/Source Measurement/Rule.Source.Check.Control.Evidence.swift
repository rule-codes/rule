internal import JSON_Macros

extension Rule.Source.Check.Control {
    @Coded
    public struct Evidence: Sendable {
        public let identity: Swift.String
        public let rule: Rule::Rule.Source.Check.ID
        public let expectation: Rule::Rule.Source.Artifact.Purpose.Control.Expectation
        public let actualFindings: Swift.Int
        public let verdict: Rule::Rule.Source.Artifact.Verdict

        public init(
            identity: Swift.String,
            rule: Rule::Rule.Source.Check.ID,
            expectation: Rule::Rule.Source.Artifact.Purpose.Control.Expectation,
            actualFindings: Swift.Int,
            verdict: Rule::Rule.Source.Artifact.Verdict
        ) {
            self.identity = identity
            self.rule = rule
            self.expectation = expectation
            self.actualFindings = actualFindings
            self.verdict = verdict
        }
    }
}
