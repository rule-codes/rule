#if Command
    package import Path
    internal import Product_Macro
    internal import Rule

    extension Rule.Index.Unit {
        @Memberwise
        package struct Source: Hashable, Sendable {
            package let file: Path::Path?
            package let record: Swift.String
        }
    }
#endif
