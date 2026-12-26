#if Command
    internal import Rule

    extension Rule.Sweep.Method {
        package var revision: Swift.Int {
            switch self {
            case .tests: 3
            case .package: 2
            case .allocations: 3
            case .validate: 1
            case .hops: 2
            case .hidden: 2
            case .interface: 1
            case .readme: 1
            case .coverage: 1
            case .conformances: 1
            case .laws: 1
            }
        }
    }
#endif
