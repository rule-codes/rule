#if Command
    internal import JSON_Macros
    internal import Product_Macro

    extension Rule.Source.Artifact {
        @Coded
        @Memberwise
        package struct Identity: Hashable, Sendable {
            package let digest: Rule::Rule.Source.Artifact.Digest
            package let schema: Rule::Rule.Source.Artifact.Schema
        }
    }
#endif
