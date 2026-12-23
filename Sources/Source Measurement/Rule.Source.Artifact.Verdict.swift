#if Command
    extension Rule.Source.Artifact {
        package enum Verdict: Sendable {
            case clean
            case findings([Rule::Rule.Source.Reason])
            case unmeasured([Rule::Rule.Source.Reason])
        }
    }

    extension Rule.Source.Artifact.Verdict: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
