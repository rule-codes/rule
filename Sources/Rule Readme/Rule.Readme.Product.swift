#if Command
    internal import Product_Macro
    internal import Rule

    extension Rule.Readme {
        @Memberwise
        package struct Product: Sendable, Hashable {
            package let name: Swift.String
            package let kind: Swift.String
        }
    }
#endif
