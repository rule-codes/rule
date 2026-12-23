#if Command
    import Product_Macro
    package import Rule

    extension Rule.Index {
        @Memberwise
        package struct Relation: Hashable, Sendable {
            package let roles: Role
            package let symbol: Symbol
        }
    }
#endif
