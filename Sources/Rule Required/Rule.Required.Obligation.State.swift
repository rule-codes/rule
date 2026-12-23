#if Command
    package import Rule

    extension Rule.Required.Obligation {
        package enum State: Hashable, Sendable {
            case met(Rule.Required.Test)
            case elsewhere(Rule.Required.Test)
            case unmet
        }
    }
#endif
