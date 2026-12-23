#if Command
    internal import Product_Macro
    internal import Rule

    extension Rule.Conformance.Reading {
        @Memberwise
        package struct Extension: Sendable, Hashable {
            package let type: Swift.String
            package let protocols: Swift.Set<Swift.String>
            package let sendableWritten: Swift.Bool
        }
    }
#endif
