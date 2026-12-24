#if Command
    internal import Rule

    extension Rule.Sweep.Method {
        package var revision: Swift.Int {
            switch self {
            case .tests: 1
            case .package: 1
            case .allocations: 1
            case .validate: 1
            case .hops: 1
            case .hidden: 1
            }
        }
    }
#endif
