internal import JSON_Macros

extension Rule.Source.Check {
    @Coded
    package struct Observation: Hashable, Sendable {
        // swift-linter:disable:next raw concept
        // REASON: the file a measurement covers, as the engine reported it and Rule::Rule.Source.Measurement.files lists it, compared whole against Source.Location.filePath and written to the measurement's JSON, where a file ID can stand for a path; looked at Path, which misdescribes a file ID and adds a parse that can fail.
        package let file: Swift.String
        package let rule: ID
        package let applicable: Swift.Bool
        package let coverage: Coverage

        package init(
            // swift-linter:disable:next raw concept
            // REASON: the file a measurement covers, as the engine reported it and Rule::Rule.Source.Measurement.files lists it, compared whole against Source.Location.filePath and written to the measurement's JSON, where a file ID can stand for a path; looked at Path, which misdescribes a file ID and adds a parse that can fail.
            file: Swift.String,
            rule: ID,
            applicable: Swift.Bool,
            coverage: Coverage
        ) {
            self.file = file
            self.rule = rule
            self.applicable = applicable
            self.coverage = coverage
        }
    }
}
