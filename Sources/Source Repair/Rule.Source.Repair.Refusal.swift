extension Rule.Source.Repair {
    public struct Refusal: Sendable, JSON.Serializable {
        public let reason: Rule_Model::Rule.Source.Reason

        public init(_ reason: Rule_Model::Rule.Source.Reason) { self.reason = reason }
    }
}

extension Rule.Source.Repair.Refusal {

    public static func serialize(_ value: Self) -> JSON { value.reason.json }

    public static func deserialize(_ json: JSON) throws(JSON.Error) -> Self {
        try Self(Rule_Model::Rule.Source.Reason(json: json))
    }
}
