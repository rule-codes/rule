#if Command
    extension Rule.Source.Artifact {
        package enum Kind: Swift.String, Hashable, Sendable, JSON.Coded {
            case swift
            case configuration
        }
    }

    extension Rule.Source.Artifact.Kind: Comparable {
        package static func < (lhs: Self, rhs: Self) -> Swift.Bool { lhs.rawValue < rhs.rawValue }
    }
#endif
