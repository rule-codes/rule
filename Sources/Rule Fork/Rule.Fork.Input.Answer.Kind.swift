#if Command
    internal import Rule

    extension Rule.Fork.Input.Answer {
        package enum Kind: Swift.String, Swift.Sendable, Swift.Hashable {
            case gives
            case refuses
            case ends
        }
    }
#endif
