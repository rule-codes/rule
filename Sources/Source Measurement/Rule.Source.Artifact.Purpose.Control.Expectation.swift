extension Rule.Source.Artifact.Purpose.Control {
    public enum Expectation: Hashable, Sendable {
        case clean
        case findings(Swift.Int)
    }
}

extension Rule.Source.Artifact.Purpose.Control.Expectation: JSON.Coded {

    public static var coder: Coder { Coder() }
}
