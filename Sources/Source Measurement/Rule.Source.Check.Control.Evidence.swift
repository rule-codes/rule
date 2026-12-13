internal import JSON_Macros

extension Rule.Source.Check.Control {
    @Coded
    package struct Evidence: Sendable {
        package let identity: Swift.String
        package let rule: Rule::Rule.Source.Check.ID
        package let expectation: Rule::Rule.Source.Artifact.Purpose.Control.Expectation
        package let actualFindings: Swift.Int
        package let verdict: Rule::Rule.Source.Artifact.Verdict

        package init(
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
