#if Command
    internal import Product_Macro
    internal import Rule

    extension Rule.Source.Repaired {
        @Memberwise
        package struct Moved: Sendable, Equatable {
            package let from: Swift.String
            package let to: Swift.String
        }
    }
#endif
