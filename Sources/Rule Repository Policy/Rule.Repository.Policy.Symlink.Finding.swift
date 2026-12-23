#if Command
    public import Git
    import Product_Macro
    public import Rule

    extension Rule.Repository.Policy.Symlink {
        @Memberwise
        public struct Finding: Sendable, Hashable {
            public let path: Git.Path
        }
    }
#endif
