extension Rule.Source.Repair {
    package struct Selection: Sendable {
        package let automaticRules: Swift.Set<Rule::Rule.Source.Check.ID>?

        package init(automaticRules: Swift.Set<Rule::Rule.Source.Check.ID>?) {
            self.automaticRules = automaticRules
        }
    }
}
