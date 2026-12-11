extension Rule.Source.Artifact {
    public enum Provenance: Hashable, Sendable {
        case authored
        case generated(Generated)
    }
}

extension Rule.Source.Artifact.Provenance: JSON.Coded {

    public static var coder: Coder { Coder() }
}
