#if Command
    internal import Package_Manager
    internal import Package_Manager_Model
    internal import Product_Macro
    public import Rule

    extension Rule.Repository.Policy.Manifest {
        @Memberwise
        public struct Document: Sendable, Equatable {
            public let name: String
            public let source: String
        }
    }
#endif
