extension Rule.Source.Repair {
    public struct Selection: Sendable {
        public let automaticRules: Swift.Set<Rule::Rule.Source.Check.ID>?

        public init(automaticRules: Swift.Set<Rule::Rule.Source.Check.ID>?) {
            self.automaticRules = automaticRules
        }
    }
}
