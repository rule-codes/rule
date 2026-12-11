internal import JSON_Macros

extension Rule.Source.Artifact {
    @Coded
    public struct Evidence: Sendable {
        public let subject: Swift.String
        public let artifact: Rule::Rule.Source.Artifact
        public let predicate: Rule::Rule.Source.Check.ID
        public let actual: Rule::Rule.Source.Artifact.Identity
        public let expected: Rule::Rule.Source.Artifact.Identity
        public let verdict: Rule::Rule.Source.Artifact.Verdict

        public init(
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
