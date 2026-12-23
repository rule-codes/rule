#if Command
    internal import Product_Macro
    internal import Rule

    extension Rule.Waiver {
        @Memberwise
        package struct Source: Sendable {
            package let path: Swift.String
            package let text: Swift.String
        }
    }
#endif
