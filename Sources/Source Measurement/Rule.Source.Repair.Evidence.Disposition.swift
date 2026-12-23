#if Command
    extension Rule.Source.Repair.Evidence {
        package enum Disposition: Hashable, Sendable {
            case unchanged
            case edits([Edit])
            case refused(Rule::Rule.Source.Reason)
        }
    }
#endif
