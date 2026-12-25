#if Command
    internal import Rule

    extension Rule.Reason {
        package enum Fault: Swift.String, CaseIterable {
            case unread = "no other job read it"
            case own = "the job that wrote it is the job that read it"
            case changed = "its code changed or is gone"
        }
    }

    extension Rule.Reason.Fault {
        package var spelled: Swift.String { rawValue }
    }
#endif
