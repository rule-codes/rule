#if Command
    import Product_Macro
    package import Rule

    extension Rule.Limits {
        @Memberwise
        package struct Test: Hashable, Sendable {
            package let id: Swift.String
            package let name: Swift.String
            package let place: Place?
        }
    }

    extension Rule.Limits.Test {
        package var filter: Swift.String {
            "^" + id.map { #"\^$.|?*+()[]{}/"#.contains($0) ? "\\\($0)" : "\($0)" }.joined() + "$"
        }
    }
#endif
