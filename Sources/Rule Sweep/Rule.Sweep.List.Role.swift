#if Command
    internal import Rule

    extension Rule.Sweep.List {
        package enum Role: Swift.String, Swift.Sendable, Swift.Equatable {
            case row
            case released
            case outside
            case package
        }
    }
#endif
