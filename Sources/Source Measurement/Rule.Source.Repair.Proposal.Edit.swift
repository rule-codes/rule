#if Command
    import Product_Macro

    extension Rule.Source.Repair.Proposal {
        @Memberwise
        package struct Edit: Hashable, Sendable {
            package let path: Swift.String
            package let expected: Swift.String
            package let replacement: [UInt8]
        }
    }
#endif
