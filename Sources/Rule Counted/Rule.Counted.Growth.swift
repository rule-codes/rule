#if Command
    internal import Rule

    extension Rule.Counted {
        package enum Growth {
        }
    }

    extension Rule.Counted.Growth {
        package static let size = 1024
    }
#endif
