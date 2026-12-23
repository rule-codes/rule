#if Command
    import Product_Macro
    package import Rule
    package import Source_Profile

    extension Rule.Source.Policy {
        @Memberwise
        package struct Configuration: Sendable {
            package let engine: Rule::Rule.Source.Engine.ID
            package let predicate: Rule::Rule.Source.Check.ID
        }
    }
#endif
