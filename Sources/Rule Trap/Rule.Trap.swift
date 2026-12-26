#if Command
    import Product_Macro
    package import Path
    package import Rule
    package import Rule_Reason

    extension Rule {
        @Memberwise
        package struct Trap: Sendable, Hashable {
            package let kind: Kind
            package let file: Path::Path
            package let line: Swift.Int
            package let column: Swift.Int
            package let code: Swift.String
            package let reason: Swift.String
            package let place: Rule.Reason.Place
            package let causes: [Cause]
        }
    }
#endif
