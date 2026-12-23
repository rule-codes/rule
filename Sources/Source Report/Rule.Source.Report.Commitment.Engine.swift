#if Command
    internal import JSON_Macros

    extension Rule.Source.Report.Commitment {
        @Coded
        package struct Engine: Equatable, Sendable {
            package let id: Rule::Rule.Source.Engine.ID
            package let artifactKinds: [Rule::Rule.Source.Artifact.Kind]
            package let controlPolicy: Controls

            package init(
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
#endif
