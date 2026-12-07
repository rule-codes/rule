extension Rule.Source.Repair {
    public struct Plan: Sendable {
        public let subject: Rule_Model::Rule.Source.Subject.Binding
        public let profile: Rule_Model::Rule.Source.Profile.Digest
        public let sources: Rule_Model::Rule.Source.Files.Digest
        public let operations: [Rule_Model::Rule.Source.Repair.Operation]
        public let refusals: [Rule_Model::Rule.Source.Repair.Refusal]
        public let postconditions: [Rule_Model::Rule.Source.Repair.Postcondition]

        public init(
            subject: Rule_Model::Rule.Source.Subject.Binding,
            profile: Rule_Model::Rule.Source.Profile.Digest,
            sources: Rule_Model::Rule.Source.Files.Digest,
            operations: [Rule_Model::Rule.Source.Repair.Operation],
            refusals: [Rule_Model::Rule.Source.Repair.Refusal],
            postconditions: [Rule_Model::Rule.Source.Repair.Postcondition]
        ) {
            self.subject = subject
            self.profile = profile
            self.sources = sources
            self.operations = operations
            self.refusals = refusals
            self.postconditions = postconditions
        }
    }
}

extension Rule.Source.Repair.Plan {
    public static let schema = 3
}

extension Rule.Source.Repair.Plan: JSON.Serializable {
    public static func serialize(_ value: Self) -> JSON {
        [
            "schema": schema.json,
            "subject": value.subject.json,
            "profile": value.profile.json,
            "sources": value.sources.json,
            "operations": value.operations.json,
            "refusals": value.refusals.json,
            "postconditions": value.postconditions.json,
        ]
    }

    public static func deserialize(_ json: JSON) throws(JSON.Error) -> Self {
        guard let object = json.dictionary else {
            throw .typeMismatch(expected: "object", got: "non-object")
        }
        guard
            Set(object.keys) == [
                "schema", "subject", "profile", "sources", "operations", "refusals",
                "postconditions",
            ]
        else {
            throw .typeMismatch(expected: "source repair plan keys", got: "foreign keys")
        }
        func required(_ key: Swift.String) throws(JSON.Error) -> JSON {
            guard let value = object[key] else { throw .missingKey(key) }
            return value
        }
        guard try Swift.Int(json: required("schema")) == schema else {
            throw .typeMismatch(expected: "source repair schema 3", got: "other schema")
        }
        return try Self(
            subject: Rule_Model::Rule.Source.Subject.Binding(json: required("subject")),
            profile: Rule_Model::Rule.Source.Profile.Digest(json: required("profile")),
            sources: Rule_Model::Rule.Source.Files.Digest(json: required("sources")),
            operations: [Rule_Model::Rule.Source.Repair.Operation](json: required("operations")),
            refusals: [Rule_Model::Rule.Source.Repair.Refusal](json: required("refusals")),
            postconditions: [Rule_Model::Rule.Source.Repair.Postcondition](json: required("postconditions"))
        )
    }
}
