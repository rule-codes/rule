#if Command
    internal import JSON_Macros
    internal import Product_Macro

    extension Rule.Source.Check {
        @Coded
        @Memberwise
        package struct ID: Hashable, Sendable {
            package let engine: Rule::Rule.Source.Engine.ID
            package let token: Swift.String
        }
    }
#endif
