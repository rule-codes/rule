#if Command
    import Product_Macro
    package import Rule

    extension Rule.Coverage {
        @Memberwise
        package struct Position: Sendable, Hashable, Comparable {
            package let line: Swift.Int
            package let column: Swift.Int
        }
    }

    extension Rule.Coverage.Position {
        package static func < (lhs: Rule.Coverage.Position, rhs: Rule.Coverage.Position) -> Swift.Bool {
            (lhs.line, lhs.column) < (rhs.line, rhs.column)
        }
    }
#endif
