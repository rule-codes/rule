extension Rule.Source.Repair.Evidence {
    public struct ID: Hashable, Sendable {
        // swift-linter:disable:next raw concept
        // REASON: the file a measurement covers, as the engine reported it and Rule_Model::Rule.Source.Measurement.files lists it, compared whole against Source.Location.filePath and written to the measurement's JSON, where a file ID can stand for a path; looked at Path, which misdescribes a file ID and adds a parse that can fail.
        public let file: Swift.String
        public let rule: Rule_Model::Rule.Source.Rule.ID

        // swift-linter:disable:next raw concept
        // REASON: the file a measurement covers, as the engine reported it and Rule_Model::Rule.Source.Measurement.files lists it, compared whole against Source.Location.filePath and written to the measurement's JSON, where a file ID can stand for a path; looked at Path, which misdescribes a file ID and adds a parse that can fail.
        public init(file: Swift.String, rule: Rule_Model::Rule.Source.Rule.ID) {
            self.file = file
            self.rule = rule
        }
    }
}

extension Rule.Source.Repair.Evidence {
    public var id: ID { .init(file: file, rule: rule) }
}
