#if Command
    extension Rule.Source.Report.Commitment.Engine {
        package enum Controls: Swift.String, Sendable, JSON.Coded {
            case required
            case transitionalExternal = "transitional-external"
        }
    }
#endif
