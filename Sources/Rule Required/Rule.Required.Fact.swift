#if Command
    import Product_Macro
    package import Rule

    extension Rule.Required {
        @Memberwise
        package struct Fact: Hashable, Sendable {
            package let name: Swift.String
            package let line: Swift.Int
            package let body: Body
            @Default(false)
            package let isSettable: Swift.Bool
            @Default(false)
            package let isFailable: Swift.Bool
            @Default(nil)
            package let construction: Rule.Required.Construction?
            @Default(nil)
            package let delegation: Rule.Required.Delegation?
        }
    }
#endif
