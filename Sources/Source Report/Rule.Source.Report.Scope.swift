extension Rule.Source.Report {
    public enum Scope: Swift.String, Sendable, JSON.Serializable {
        case workspace
        case partial
    }
}

extension Rule.Source.Report.Scope {

    public static func serialize(_ scope: Rule.Source.Report.Scope) -> JSON { scope.rawValue.json }

    public static func deserialize(_ json: JSON) throws(JSON.Error) -> Self {
        let value = try Swift.String(json: json)
        guard let scope = Self(rawValue: value) else {
            throw .typeMismatch(expected: "workspace or partial", got: value)
        }
        return scope
    }
}
