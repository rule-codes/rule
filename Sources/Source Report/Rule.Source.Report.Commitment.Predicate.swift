internal import JSON_Macros

extension Rule.Source.Report.Commitment {
    @Coded
    public struct Predicate: Equatable, Sendable {
        public let id: Rule::Rule.Source.Check.ID
        public let artifactKinds: [Rule::Rule.Source.Artifact.Kind]

        public init(
            id: Rule::Rule.Source.Check.ID,
            artifactKinds: [Rule::Rule.Source.Artifact.Kind]
        ) {
            self.id = id
            self.artifactKinds = artifactKinds.sorted()
        }
    }
}
