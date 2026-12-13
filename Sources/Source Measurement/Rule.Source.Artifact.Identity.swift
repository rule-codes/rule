internal import JSON_Macros

extension Rule.Source.Artifact {
    @Coded
    package struct Identity: Hashable, Sendable {
        package let digest: Rule::Rule.Source.Artifact.Digest
        package let schema: Rule::Rule.Source.Artifact.Schema

        package init(digest: Rule::Rule.Source.Artifact.Digest, schema: Rule::Rule.Source.Artifact.Schema) {
            self.digest = digest
            self.schema = schema
        }
    }
}
