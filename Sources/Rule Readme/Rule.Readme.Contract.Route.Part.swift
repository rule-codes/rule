#if Command
    import Rule

    extension Rule.Readme.Contract.Route {
        enum Part: Sendable, Hashable {
            case base(Swift.String)
            case literal(Swift.String)
            case value(Swift.String?, ending: Swift.String)
            case target
            case query(Swift.String, Swift.String)
        }
    }
#endif
