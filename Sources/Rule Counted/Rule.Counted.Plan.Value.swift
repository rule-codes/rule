#if Command
    internal import Rule

    extension Rule.Counted.Plan {
        package struct Value: Sendable, Hashable {
            package let name: Swift.String
            package let type: Swift.String
            package let expression: Swift.String
            package let uses: [Swift.String]
            package var maker: Swift.String? = nil
        }
    }
#endif
