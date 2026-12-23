#if Command
    internal import JSON_Macros

    extension Rule.Source.Report.Commitment {
        @Coded
        package struct Predicate: Equatable, Sendable {
            package let id: Rule::Rule.Source.Check.ID
            package let artifactKinds: [Rule::Rule.Source.Artifact.Kind]

            package init(
                id: Rule::Rule.Source.Check.ID,
                artifactKinds: [Rule::Rule.Source.Artifact.Kind]
            ) {
                self.id = id
                self.artifactKinds = artifactKinds.sorted()
            }
        }
    }
#endif
