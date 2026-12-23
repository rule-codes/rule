#if Command
    import Product_Macro
    package import Rule
    package import Source_Profile

    extension Rule.Source.Policy {
        @Memberwise
        package struct Lint: Sendable {
            package let document: Document
            package let rules: [Rule::Rule.Source.Check.ID]
            package let correctable: [Rule::Rule.Source.Check.ID]
        }
    }
#endif
