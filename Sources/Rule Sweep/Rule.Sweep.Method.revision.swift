#if Command
    internal import Rule

    extension Rule.Sweep.Method {
        package var revision: Swift.Int {
            switch self {
            case .tests: 1
            case .package: 1
            case .allocations: 2
            case .validate: 1
            case .hops: 2
            case .hidden: 2
            }
        }
    }
#endif
