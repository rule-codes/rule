#if Command
    internal import Rule

    extension Rule.Required.Span {
        package enum Role: Hashable, Sendable {
            case test
            case helper
            case suite
        }
    }
#endif
