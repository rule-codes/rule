#if Command
    internal import Rule

    extension Rule.Trap {
        struct Verdict {
            var safe: Swift.Bool
            var ways: [Swift.Set<Swift.String>] = []
        }
    }
#endif
