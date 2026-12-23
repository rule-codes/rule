#if Command
    internal import JSON_Macros
    internal import Product_Macro

    extension Rule.Source.Artifact.Purpose {
        @Coded
        @Memberwise
        package struct Control: Hashable, Sendable {
            package let identity: Swift.String
            package let predicate: Rule::Rule.Source.Check.ID
            package let expectation: Expectation
        }
    }
#endif
