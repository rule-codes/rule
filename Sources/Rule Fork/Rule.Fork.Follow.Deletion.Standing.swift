#if Command
    internal import Rule

    extension Rule.Fork.Follow.Deletion {
        package enum Standing: Swift.String, Swift.Sendable, Swift.Hashable {
            case removed = "removed here too"
            case kept = "the fork has its own, which stays"
            case absent = "the fork had removed it"
        }
    }
#endif
