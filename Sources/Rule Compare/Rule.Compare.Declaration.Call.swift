#if Command
    import Product_Macro
    import Rule

    extension Rule.Compare.Declaration {
        @Memberwise
        package struct Call: Sendable, Hashable {
            package let name: Swift.String
            package let labels: [Swift.String]
        }
    }
#endif
