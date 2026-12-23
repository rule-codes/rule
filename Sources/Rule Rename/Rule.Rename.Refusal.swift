#if Command
    import Product_Macro
    package import Rule

    extension Rule.Rename {
        @Memberwise
        package struct Refusal: Swift.Error, Sendable, Hashable {
            package let site: Rule.Rename.Site
            package let reason: Swift.String
        }
    }
#endif
