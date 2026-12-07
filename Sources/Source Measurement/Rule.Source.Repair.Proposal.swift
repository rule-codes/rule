extension Rule.Source.Repair {
    public struct Proposal: Sendable {
        public let edits: [Edit]
        public let refusals: [Rule_Model::Rule.Source.Reason]

        public init(edits: [Edit], refusals: [Rule_Model::Rule.Source.Reason] = []) {
            self.edits = edits
            self.refusals = refusals
        }
    }
}
