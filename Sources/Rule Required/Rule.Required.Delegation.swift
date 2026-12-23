#if Command
    internal import Rule

    extension Rule.Required {
        package enum Delegation: Hashable, Sendable {
            case fixed
            case forwarding
        }
    }
#endif
