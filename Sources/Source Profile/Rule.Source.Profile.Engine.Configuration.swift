#if Command
    package import Path
    import Product_Macro

    extension Rule.Source.Profile.Engine {
        @Memberwise
        package struct Configuration: Equatable, Sendable {
            package let digest: Rule::Rule.Source.Profile.Digest
            package let path: Path::Path
        }
    }
#endif
