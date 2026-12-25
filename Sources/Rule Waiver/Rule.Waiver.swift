#if Command
    internal import Product_Macro
    package import Path
    package import Rule
    package import Rule_Reason

    extension Rule {
        @Memberwise
        package struct Waiver: Sendable, Hashable {
            package let kind: Kind
            package let file: Path::Path
            package let line: Swift.Int
            package let subject: Swift.String
            package let text: Swift.String
            package let place: Rule.Reason.Place
        }
    }
#endif
