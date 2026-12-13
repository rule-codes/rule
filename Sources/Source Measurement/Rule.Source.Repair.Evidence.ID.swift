extension Rule.Source.Repair.Evidence {
    package struct ID: Hashable, Sendable {
        // swift-linter:disable:next raw concept
        // REASON: the file a measurement covers, as the engine reported it and Rule::Rule.Source.Measurement.files lists it, compared whole against Source.Location.filePath and written to the measurement's JSON, where a file ID can stand for a path; looked at Path, which misdescribes a file ID and adds a parse that can fail.
        package let file: Swift.String
        package let rule: Rule::Rule.Source.Check.ID

        // swift-linter:disable:next raw concept
        // REASON: the file a measurement covers, as the engine reported it and Rule::Rule.Source.Measurement.files lists it, compared whole against Source.Location.filePath and written to the measurement's JSON, where a file ID can stand for a path; looked at Path, which misdescribes a file ID and adds a parse that can fail.
        package init(file: Swift.String, rule: Rule::Rule.Source.Check.ID) {
            self.file = file
            self.rule = rule
        }
    }
}

extension Rule.Source.Repair.Evidence {
    package var id: ID { .init(file: file, rule: rule) }
}
