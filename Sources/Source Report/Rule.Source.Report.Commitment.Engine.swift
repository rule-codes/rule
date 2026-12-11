internal import JSON_Macros

extension Rule.Source.Report.Commitment {
    @Coded
    public struct Engine: Equatable, Sendable {
        public let id: Rule::Rule.Source.Engine.ID
        public let artifactKinds: [Rule::Rule.Source.Artifact.Kind]
        public let controlPolicy: Controls

        public init(
            id: Rule::Rule.Source.Engine.ID,
            artifactKinds: [Rule::Rule.Source.Artifact.Kind],
            controlPolicy: Controls = .required
        ) {
            self.id = id
            self.artifactKinds = artifactKinds.sorted()
            self.controlPolicy = controlPolicy
        }
    }
}
