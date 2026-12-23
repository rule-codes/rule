#if Command
    internal import JSON
    internal import Product_Macro
    internal import Rule

    extension Rule.Composition.Plan {
        @Memberwise
        package struct Part: Swift.Sendable, Swift.Equatable {
            package var id: Swift.String
            package var tested: [Swift.String]
            package var members: [Swift.String]
            package var files: Swift.Int
        }
    }
#endif
