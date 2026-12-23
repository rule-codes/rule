#if Command
    extension Rule.Source.Repair {
        package enum Capability: Hashable, Sendable {
            case automatic
            case guarded
            case transactional
            case unavailable(Rule::Rule.Source.Reason)
        }
    }
#endif
