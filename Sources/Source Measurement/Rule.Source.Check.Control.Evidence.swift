#if Command
    internal import JSON_Macros
    internal import Product_Macro

    extension Rule.Source.Check.Control {
        @Coded
        @Memberwise
        package struct Evidence: Sendable {
            package let identity: Swift.String
            package let rule: Rule::Rule.Source.Check.ID
            package let expectation: Rule::Rule.Source.Artifact.Purpose.Control.Expectation
            package let actualFindings: Swift.Int
            package let verdict: Rule::Rule.Source.Artifact.Verdict
        }
    }
#endif
