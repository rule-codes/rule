#if Command
    import Product_Macro
    package import Rule

    extension Rule.Conformance {
        @Memberwise
        package struct Question: Sendable, Hashable {
            package let subject: Subject
            package let conformance: Name
            package let type: Swift.String
        }
    }
#endif
