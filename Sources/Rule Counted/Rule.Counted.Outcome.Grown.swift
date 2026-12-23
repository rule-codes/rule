#if Command
    import Product_Macro
    package import Rule

    extension Rule.Counted.Outcome {
        @Memberwise
        package struct Grown: Sendable, Hashable {
            @Memberwise
            package struct Amounts: Sendable, Hashable {
                package let calls: Swift.Int
                package let bytes: Swift.Int
            }

            package let size: Swift.Int
            package let small: Amounts
            package let large: Amounts
        }
    }
#endif
