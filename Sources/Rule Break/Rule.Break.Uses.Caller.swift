#if Command
    internal import Rule

    extension Rule.Break.Uses {
        enum Caller: Sendable, Hashable {
            case hash
            case function(Swift.String)
            case other
        }
    }
#endif
