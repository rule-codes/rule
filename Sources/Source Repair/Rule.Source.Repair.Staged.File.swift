#if Command
    package import Git
    import Product_Macro
    extension Rule.Source.Repair.Staged {
        @Memberwise
        package struct File: Hashable, Sendable {
            package let path: Git.Path
            package let contents: [UInt8]?
        }
    }
#endif
