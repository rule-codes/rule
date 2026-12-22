extension Rule.Source.Repair.Evidence {
    package struct ID: Hashable, Sendable {
        package let file: Swift.String
        package let rule: Rule::Rule.Source.Check.ID

        package init(file: Swift.String, rule: Rule::Rule.Source.Check.ID) {
            self.file = file
            self.rule = rule
        }
    }
}

extension Rule.Source.Repair.Evidence {
    package var id: ID { .init(file: file, rule: rule) }
}
