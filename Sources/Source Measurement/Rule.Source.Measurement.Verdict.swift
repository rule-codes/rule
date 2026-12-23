#if Command
    extension Rule.Source.Measurement {
        package enum Verdict: Sendable {
            case clean
            case findings([Rule::Rule.Source.Finding])
            case unmeasured([Rule::Rule.Source.Reason])
            case notRequested
        }
    }
#endif
