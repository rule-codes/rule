extension Rule.Source.Artifact {
    public enum Kind: Swift.String, Hashable, Sendable, JSON.Serializable {
        case swift
        case configuration
    }
}

extension Rule.Source.Artifact.Kind: Comparable {
    public static func < (lhs: Self, rhs: Self) -> Swift.Bool { lhs.rawValue < rhs.rawValue }
}

extension Rule.Source.Artifact.Kind {

    public static func serialize(_ kind: Rule.Source.Artifact.Kind) -> JSON { kind.rawValue.json }

    public static func deserialize(_ json: JSON) throws(JSON.Error) -> Self {
        let value = try Swift.String(json: json)
        guard let kind = Self(rawValue: value) else {
            throw .typeMismatch(expected: "swift or configuration", got: value)
        }
        return kind
    }
}
