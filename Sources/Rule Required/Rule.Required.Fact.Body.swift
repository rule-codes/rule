#if Command
    internal import Rule

    extension Rule.Required.Fact {
        package enum Body: Hashable, Sendable {
            case absent
            case stored
            case constant
            case assigning
            case written
        }
    }
#endif
