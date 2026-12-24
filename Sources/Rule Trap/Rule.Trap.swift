#if Command
    import Product_Macro
    package import Rule

    extension Rule {
        @Memberwise
        package struct Trap: Sendable, Hashable {
            package let kind: Kind
            package let file: Swift.String
            package let line: Swift.Int
            package let column: Swift.Int
            package let code: Swift.String
            package let reason: Swift.String
            package let key: Swift.String
        }
    }
#endif
