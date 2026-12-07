extension Rule.Source.Report.Commitment.Engine {
    public enum Controls: Swift.String, Sendable, JSON.Serializable {
        case required
        case transitionalExternal = "transitional-external"
    }
}

extension Rule.Source.Report.Commitment.Engine.Controls {

    public static func serialize(_ controls: Rule.Source.Report.Commitment.Engine.Controls) -> JSON { controls.rawValue.json }

    public static func deserialize(_ json: JSON) throws(JSON.Error) -> Self {
        let token = try Swift.String(json: json)
        guard let value = Self(rawValue: token) else {
            throw .typeMismatch(expected: "engine control policy", got: token)
        }
        return value
    }
}
