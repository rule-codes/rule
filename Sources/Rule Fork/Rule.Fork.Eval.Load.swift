#if Command
    internal import Rule

    extension Rule.Fork.Eval {
        package enum Load: Swift.String, Swift.Sendable, Swift.Hashable, Swift.CaseIterable {
            case benchmarks
            case package
            case tests
        }
    }

    extension Rule.Fork.Eval.Load {
        package var said: Swift.String {
            switch self {
            case .benchmarks: "the original's own benchmarks"
            case .package: "the fork's package of benchmarks"
            case .tests: "the original's tests, a weak load"
            }
        }
    }
#endif
