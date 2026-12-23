#if Command
    internal import Product_Macro
    internal import Rule

    extension Rule.Index.Unit {
        @Memberwise
        package struct Source: Hashable, Sendable {
            package let file: Swift.String
            package let record: Swift.String
        }
    }
#endif
