#if Command
    internal import JSON_Macros
    internal import JSON_Version
    internal import Product_Macro
    package import Version

    extension Rule.Source.Artifact.Provenance {
        @Coded
        @Memberwise
        package struct Generated: Hashable, Sendable {
            package let owner: Rule::Rule.Source.Artifact.Provenance.Owner
            package let input: Swift.String
            package let revision: Version.Opaque
            package let digest: Rule::Rule.Source.Artifact.Digest
        }
    }
#endif
