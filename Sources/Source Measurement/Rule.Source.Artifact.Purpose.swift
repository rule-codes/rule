#if Command
    extension Rule.Source.Artifact {
        package enum Purpose: Hashable, Sendable {
            case governedSource
            case generatedPolicy
            case control(Control)
        }
    }

    extension Rule.Source.Artifact.Purpose: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
