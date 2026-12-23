#if Command
    import Product_Macro
    public import Rule

    extension Rule.Repository.Policy.Support {
        @Memberwise
        public struct Finding: Sendable, Equatable {
            public let target: Swift.String
            public let dependency: Swift.String
        }
    }
#endif
