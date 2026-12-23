#if Command
    internal import Rule

    extension Rule.Waiver {
        package enum Safety: Swift.String, Sendable, CaseIterable {
            case lock
            case atomic
            case immutable
            case owned
            case confined
            case synchronized
            case runtime
            case upstream
            case caller
        }
    }
#endif
