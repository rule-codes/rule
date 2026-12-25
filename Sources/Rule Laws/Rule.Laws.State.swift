#if Command
    internal import Rule

    extension Rule.Laws {
        package enum State: Swift.String, Sendable, Hashable {
            case green
            case red
            case empty
        }
    }
#endif
