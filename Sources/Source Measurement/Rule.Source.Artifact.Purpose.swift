extension Rule.Source.Artifact {
    public enum Purpose: Hashable, Sendable {
        case governedSource
        case generatedPolicy
        case control(Control)
    }
}

extension Rule.Source.Artifact.Purpose: JSON.Coded {

    public static var coder: Coder { Coder() }
}
