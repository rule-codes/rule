#if Command
    internal import JSON
    internal import Product_Macro
    internal import Rule
    internal import Rule_Composition

    extension Rule.Sweep.Groups {
        @Memberwise
        package struct Exception: Swift.Sendable, Swift.Equatable {
            package var name: Swift.String
            package var detail: Swift.String
        }
    }
#endif
