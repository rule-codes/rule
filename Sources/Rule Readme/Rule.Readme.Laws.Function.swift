#if Command
    internal import Product_Macro
    internal import Rule

    extension Rule.Readme.Laws {
        @Memberwise
        package struct Function: Sendable, Hashable {
            package let name: Swift.String
        }
    }
#endif
