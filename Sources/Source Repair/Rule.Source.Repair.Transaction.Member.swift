extension Rule.Source.Repair.Transaction {
    package struct Member: Sendable {
        package let plan: Rule::Rule.Source.Repair.Plan
        package let subject: Rule::Rule.Source.Subject.Binding
        package let profile: Rule::Rule.Source.Profile.Digest
        package let sources: Rule::Rule.Source.Files.Digest
        package let files: Rule::Rule.Source.Repair.Disk

        package init(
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
