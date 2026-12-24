#if Command
    import Product_Macro
    package import Rule

    extension Rule.Counted {
        @Memberwise
        package struct Parameter: Sendable, Hashable {
            package let label: Swift.String?
            package let type: Swift.String
            package let defaulted: Swift.Bool
            @Default(nil)
            package let closure: Closure?
            @Default(false)
            package let isInout: Swift.Bool
        }
    }
#endif
