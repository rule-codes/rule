#if Command
    import Rule

    extension Rule.Application.Allocations {
        enum Settled {
            case ran
            case failed([Swift.String])
            case stopped(Swift.String)
            case notbuilt([Swift.String], [Swift.String])
        }
    }
#endif
