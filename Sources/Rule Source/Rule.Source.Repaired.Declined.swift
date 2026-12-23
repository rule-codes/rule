#if Command
    internal import Product_Macro
    internal import Rule

    extension Rule.Source.Repaired {
        @Memberwise
        package struct Declined: Sendable, Equatable {
            package let file: Swift.String
            package let reason: Swift.String
        }
    }
#endif
