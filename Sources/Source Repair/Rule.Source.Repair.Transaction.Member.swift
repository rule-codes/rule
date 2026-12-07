extension Rule.Source.Repair.Transaction {
    public struct Member: Sendable {
        public let plan: Rule::Rule.Source.Repair.Plan
        public let subject: Rule::Rule.Source.Subject.Binding
        public let profile: Rule::Rule.Source.Profile.Digest
        public let sources: Rule::Rule.Source.Files.Digest
        public let files: Rule::Rule.Source.Repair.Disk

        public init(
            plan: Rule::Rule.Source.Repair.Plan,
            subject: Rule::Rule.Source.Subject.Binding,
            profile: Rule::Rule.Source.Profile.Digest,
            sources: Rule::Rule.Source.Files.Digest,
            files: Rule::Rule.Source.Repair.Disk
        ) {
            self.plan = plan
            self.subject = subject
            self.profile = profile
            self.sources = sources
            self.files = files
        }
    }
}
