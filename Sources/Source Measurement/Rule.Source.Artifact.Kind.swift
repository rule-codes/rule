extension Rule.Source.Artifact {
    public enum Kind: Swift.String, Hashable, Sendable, JSON.Coded {
        case swift
        case configuration
    }
}

extension Rule.Source.Artifact.Kind: Comparable {
    public static func < (lhs: Self, rhs: Self) -> Swift.Bool { lhs.rawValue < rhs.rawValue }
}
