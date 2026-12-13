extension Rule.Source.Repair {
    package struct Plan: Sendable {
        package let subject: Rule::Rule.Source.Subject.Binding
        package let profile: Rule::Rule.Source.Profile.Digest
        package let sources: Rule::Rule.Source.Files.Digest
        package let operations: [Rule::Rule.Source.Repair.Operation]
        package let refusals: [Rule::Rule.Source.Repair.Refusal]
        package let postconditions: [Rule::Rule.Source.Repair.Postcondition]

        package init(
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
    package static let schema = 3
}

extension Rule.Source.Repair.Plan: JSON.Coded {

    package static var coder: Coder { Coder() }
}
