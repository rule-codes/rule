#if Command
    extension Rule.Source.Report.Complete {
        package enum Error: Swift.Error, Sendable, Equatable {
            case partial
            case references
            case commitment
            case subjects
            case engines(Swift.String)
            case coverage(Swift.String)
            case artifacts(Swift.String)
        }
    }
#endif
