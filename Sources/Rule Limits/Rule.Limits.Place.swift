#if Command
    internal import Product_Macro
    internal import Rule

    extension Rule.Limits {
        @Memberwise
        package struct Place: Hashable, Sendable {
            package let source: Swift.String
            package let line: Swift.Int
        }
    }

    extension Rule.Limits.Place: CustomStringConvertible {
        package var description: Swift.String { "\(source):\(line)" }
    }
#endif
