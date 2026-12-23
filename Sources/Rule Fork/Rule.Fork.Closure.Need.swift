#if Command
    internal import Rule

    extension Rule.Fork.Closure {
        package enum Need: Swift.String, Swift.Sendable, Swift.Hashable, Swift.CaseIterable {
            case library
            case tests
        }
    }
#endif
