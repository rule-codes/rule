extension Rule.Source.Repair {
    public struct Plan: Sendable {
        public let subject: Rule::Rule.Source.Subject.Binding
        public let profile: Rule::Rule.Source.Profile.Digest
        public let sources: Rule::Rule.Source.Files.Digest
        public let operations: [Rule::Rule.Source.Repair.Operation]
        public let refusals: [Rule::Rule.Source.Repair.Refusal]
        public let postconditions: [Rule::Rule.Source.Repair.Postcondition]

        public init(
            subject: Rule::Rule.Source.Subject.Binding,
            profile: Rule::Rule.Source.Profile.Digest,
            sources: Rule::Rule.Source.Files.Digest,
            operations: [Rule::Rule.Source.Repair.Operation],
            refusals: [Rule::Rule.Source.Repair.Refusal],
            postconditions: [Rule::Rule.Source.Repair.Postcondition]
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

extension Rule.Source.Repair.Plan: JSON.Coded {

    public static var coder: Coder { Coder() }
}
