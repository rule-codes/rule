#if Command
    package import Git
    internal import Git_JSON
    internal import JSON_Macros
    internal import Product_Macro

    extension Rule.Source {
        @Coded
        @Memberwise
        package struct Artifact: Hashable, Sendable {
            package let path: Git.Path
            package let kind: Kind
            package let purpose: Purpose
            package let provenance: Provenance
            package let digest: Digest
        }
    }
#endif
