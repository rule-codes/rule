#if Command
    internal import Rule

    extension Rule.Trap.Listing {
        enum List: Hashable {
            case places
            case undecided
            case waiting
            case stated
            case harmless
        }
    }
#endif
