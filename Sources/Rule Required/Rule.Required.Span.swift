#if Command
    import Product_Macro
    package import Rule

    extension Rule.Required {
        @Memberwise
        package struct Span: Hashable, Sendable {
            package let name: Swift.String
            package let line: Swift.Int
            package let lines: Swift.ClosedRange<Swift.Int>
            package let role: Role
            @Default(false)
            package let expects: Swift.Bool
            @Default(false)
            package let refuses: Swift.Bool
            @Default(false)
            package let compares: Swift.Bool
            @Default(nil)
            package let body: Body?
        }
    }
#endif
