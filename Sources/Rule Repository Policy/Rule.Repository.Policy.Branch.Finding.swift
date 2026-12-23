#if Command
    public import Git
    public import Package_Manager
    public import Package_Manager_Model
    import Product_Macro
    public import Rule

    extension Rule.Repository.Policy.Branch {
        @Memberwise
        public struct Finding: Swift.Sendable, Swift.Hashable {
            public let document: Swift.String
            public let url: Package.Manifest.Dependency.Location
            public let branch: Git.Branch
        }
    }
#endif
