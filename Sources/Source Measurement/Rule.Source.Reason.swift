#if Command
    internal import JSON_Macros
    internal import Product_Macro

    extension Rule.Source {
        @Coded
        @Memberwise
        package struct Reason: Swift.Error, Hashable, Sendable {
            package let code: Swift.String
            package let detail: Swift.String
        }
    }
#endif
