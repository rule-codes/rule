#if Command
    internal import Rule

    extension Rule.Trap {
        package enum Kind: Swift.String, Sendable, Hashable, CaseIterable {
            case unwrap
            case `try`
            case cast
            case fatal
            case precondition
            case assertion
            case index
            case arithmetic
            case conversion
            case range
            case unowned
            case call
            case unseen
        }
    }
#endif
