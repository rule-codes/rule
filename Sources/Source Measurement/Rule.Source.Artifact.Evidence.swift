internal import JSON_Macros

extension Rule.Source.Artifact {
    @Coded
    package struct Evidence: Sendable {
        package let subject: Swift.String
        package let artifact: Rule::Rule.Source.Artifact
        package let predicate: Rule::Rule.Source.Check.ID
        package let actual: Rule::Rule.Source.Artifact.Identity
        package let expected: Rule::Rule.Source.Artifact.Identity
        package let verdict: Rule::Rule.Source.Artifact.Verdict

        package init(
            subject: Swift.String,
            artifact: Rule::Rule.Source.Artifact,
            predicate: Rule::Rule.Source.Check.ID,
            actual: Rule::Rule.Source.Artifact.Identity,
            expected: Rule::Rule.Source.Artifact.Identity,
            verdict: Rule::Rule.Source.Artifact.Verdict
        ) {
            self.subject = subject
            self.artifact = artifact
            self.predicate = predicate
            self.actual = actual
            self.expected = expected
            self.verdict = verdict
        }
    }
}
