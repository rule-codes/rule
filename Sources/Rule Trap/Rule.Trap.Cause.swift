#if Command
    package import Path
    internal import Product_Macro
    package import Rule
    package import Rule_Reason

    extension Rule.Trap {
        @Memberwise
        package struct Cause: Sendable, Hashable {
            package let package: Swift.String
            package let file: Path::Path
            package let line: Swift.Int
            package let column: Swift.Int
            package let place: Rule.Reason.Place
        }
    }
#endif
