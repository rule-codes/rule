internal import JSON_Macros

extension Rule.Source.Artifact.Provenance {
    @Coded
    public struct Generated: Hashable, Sendable {
        public let owner: Rule::Rule.Source.Artifact.Provenance.Owner
        public let input: Swift.String
        public let revision: Swift.String
        public let digest: Rule::Rule.Source.Artifact.Digest

        public init(
            owner: Rule::Rule.Source.Artifact.Provenance.Owner,
            input: Swift.String,
            revision: Swift.String,
            digest: Rule::Rule.Source.Artifact.Digest
        ) {
            self.owner = owner
            self.input = input
            self.revision = revision
            self.digest = digest
        }
    }
}
