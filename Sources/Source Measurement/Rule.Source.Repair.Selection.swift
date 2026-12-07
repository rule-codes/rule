extension Rule.Source.Repair {
    public struct Selection: Sendable {
        public let automaticRules: Swift.Set<Rule_Model::Rule.Source.Rule.ID>?

        public init(automaticRules: Swift.Set<Rule_Model::Rule.Source.Rule.ID>?) {
            self.automaticRules = automaticRules
        }
    }
}
