#if Command
    import Product_Macro
    package import Rule
    extension Rule.Usage {
        @Memberwise
        package struct Use: Sendable, Hashable {
            package let name: Name
            package let dependents: [Swift.String]
        }
    }

    extension Rule.Usage.Use {
        package var unused: Swift.Bool { dependents.isEmpty }
    }
#endif
