#if Command
    import Rule

    extension Rule.Readme.Contract.Route {
        enum Part: Sendable, Hashable {
            case literal(Swift.String)
            case value
            case target
            case other
        }
    }
#endif
