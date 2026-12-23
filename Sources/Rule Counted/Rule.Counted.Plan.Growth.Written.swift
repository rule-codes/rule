#if Command
    internal import Product_Macro
    internal import Rule

    extension Rule.Counted.Plan.Growth {
        @Memberwise
        package struct Written: Sendable, Hashable {
            package let expression: Swift.String
            package let uses: [Swift.String]
            package let setup: [Swift.String]
        }
    }
#endif
