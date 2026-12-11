internal import JSON_Macros

extension Rule.Source.Artifact {
    @Coded
    public struct Identity: Hashable, Sendable {
        public let digest: Rule::Rule.Source.Artifact.Digest
        public let schema: Rule::Rule.Source.Artifact.Schema

        public init(digest: Rule::Rule.Source.Artifact.Digest, schema: Rule::Rule.Source.Artifact.Schema) {
            self.digest = digest
            self.schema = schema
        }
    }
}
