internal import JSON_Macros

extension Rule.Source.Artifact.Provenance {
    @Coded
    package struct Generated: Hashable, Sendable {
        package let owner: Rule::Rule.Source.Artifact.Provenance.Owner
        package let input: Swift.String
        package let revision: Swift.String
        package let digest: Rule::Rule.Source.Artifact.Digest

        package init(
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
