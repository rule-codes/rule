#if Command
    extension Rule.Source.Artifact.Purpose.Control {
        package enum Expectation: Hashable, Sendable {
            case clean
            case findings(Swift.Int)
        }
    }

    extension Rule.Source.Artifact.Purpose.Control.Expectation: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
