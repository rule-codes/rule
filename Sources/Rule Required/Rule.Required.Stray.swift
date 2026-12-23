#if Command
    import Product_Macro
    package import Rule

    extension Rule.Required {
        @Memberwise
        package struct Stray: Hashable, Sendable {
            package let test: Test
            package let source: Swift.String?
        }
    }

    extension Rule.Required.Stray {
        package static let broken = "J2"
    }
#endif
