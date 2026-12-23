#if Command
    extension Rule.Source.Artifact {
        package enum Provenance: Hashable, Sendable {
            case authored
            case generated(Generated)
        }
    }

    extension Rule.Source.Artifact.Provenance: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
