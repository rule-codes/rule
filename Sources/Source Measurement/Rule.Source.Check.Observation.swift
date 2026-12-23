#if Command
    internal import JSON_Macros
    internal import Product_Macro

    extension Rule.Source.Check {
        @Coded
        @Memberwise
        package struct Observation: Hashable, Sendable {
            package let file: Swift.String
            package let rule: ID
            package let applicable: Swift.Bool
            package let coverage: Coverage
        }
    }
#endif
