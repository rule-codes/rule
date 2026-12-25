#if Command
    internal import Product_Macro
    package import Path
    internal import Rule

    extension Rule.Waiver {
        @Memberwise
        package struct Source: Sendable {
            package let path: Path::Path
            package let text: Swift.String
        }
    }
#endif
