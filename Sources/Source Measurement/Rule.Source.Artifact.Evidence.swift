#if Command
    internal import JSON_Macros
    internal import Product_Macro

    extension Rule.Source.Artifact {
        @Coded
        @Memberwise
        package struct Evidence: Sendable {
            package let subject: Swift.String
            package let artifact: Rule::Rule.Source.Artifact
            package let predicate: Rule::Rule.Source.Check.ID
            package let actual: Rule::Rule.Source.Artifact.Identity
            package let expected: Rule::Rule.Source.Artifact.Identity
            package let verdict: Rule::Rule.Source.Artifact.Verdict
        }
    }
#endif
