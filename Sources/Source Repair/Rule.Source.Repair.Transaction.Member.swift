extension Rule.Source.Repair.Transaction {
    public struct Member: Sendable {
        public let plan: Rule_Model::Rule.Source.Repair.Plan
        public let subject: Rule_Model::Rule.Source.Subject.Binding
        public let profile: Rule_Model::Rule.Source.Profile.Digest
        public let sources: Rule_Model::Rule.Source.Files.Digest
        public let files: Rule_Model::Rule.Source.Repair.Disk

        public init(
            plan: Rule_Model::Rule.Source.Repair.Plan,
            subject: Rule_Model::Rule.Source.Subject.Binding,
            profile: Rule_Model::Rule.Source.Profile.Digest,
            sources: Rule_Model::Rule.Source.Files.Digest,
            files: Rule_Model::Rule.Source.Repair.Disk
        ) {
            self.plan = plan
            self.subject = subject
            self.profile = profile
            self.sources = sources
            self.files = files
        }
    }
}
