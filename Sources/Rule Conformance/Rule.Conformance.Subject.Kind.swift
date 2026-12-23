#if Command
    internal import Rule

    extension Rule.Conformance.Subject {
        package enum Kind: Sendable, Hashable {
            case `struct`
            case `enum`
        }
    }
#endif
