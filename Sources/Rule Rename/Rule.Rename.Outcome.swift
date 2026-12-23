#if Command
    import Product_Macro
    package import Rule

    extension Rule.Rename {
        @Memberwise
        package struct Outcome: Sendable {
            package let text: Swift.String
            package let applied: [Rule.Rename.Site]
            package let refused: [Rule.Rename.Refusal]
        }
    }
#endif
