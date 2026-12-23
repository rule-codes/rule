#if Command
    import Product_Macro

    extension Rule.Source.Repair {
        @Memberwise
        package struct Selection: Sendable {
            package let automaticRules: Swift.Set<Rule::Rule.Source.Check.ID>?
        }
    }
#endif
