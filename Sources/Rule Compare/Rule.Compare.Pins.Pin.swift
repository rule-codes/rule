#if Command
    package import Git
    import Product_Macro
    import Rule

    extension Rule.Compare.Pins {
        @Memberwise
        package struct Pin: Sendable, Equatable {
            package let checkout: Swift.String
            package let revision: Git.Object.ID
            package var version: Swift.String? = nil
        }
    }
#endif
