internal import JSON_Macros

extension Rule.Source.Repair {
    @Coded
    package struct Evidence: Hashable, Sendable {
        // swift-linter:disable:next raw concept
        // REASON: the file a measurement covers, as the engine reported it and Rule::Rule.Source.Measurement.files lists it, compared whole against Source.Location.filePath and written to the measurement's JSON, where a file ID can stand for a path; looked at Path, which misdescribes a file ID and adds a parse that can fail.
        package let file: Swift.String
        package let rule: Rule::Rule.Source.Check.ID
        package let disposition: Disposition

        // swift-linter:disable:next raw concept
        // REASON: the file a measurement covers, as the engine reported it and Rule::Rule.Source.Measurement.files lists it, compared whole against Source.Location.filePath and written to the measurement's JSON, where a file ID can stand for a path; looked at Path, which misdescribes a file ID and adds a parse that can fail.
        package init(file: Swift.String, rule: Rule::Rule.Source.Check.ID, disposition: Disposition) {
            self.file = file
            self.rule = rule
            self.disposition = disposition
        }
    }
}

extension Rule.Source.Repair.Evidence {
    package static func refusals(for findings: [Rule::Rule.Source.Finding]) -> [Self] {
        var keys: Swift::Set<Swift::String> = []
        var evidence: [Self] = []
        for finding in findings {
            guard case .unavailable(let reason) = finding.repair,
                let file = finding.diagnostic.location.file.path,
                keys.insert(file + "\u{0}" + finding.rule.engine.token + "\u{0}" + finding.rule.token)
                    .inserted
            else { continue }
            evidence.append(.init(file: file, rule: finding.rule, disposition: .refused(reason)))
        }
        return evidence
    }
}

extension Rule.Source.Repair.Evidence {
    // swift-linter:disable:next raw concept
    // REASON: the file as the engine named it, the subject's root, / and the artifact's path, compared by that prefix and written to the report; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
    package typealias Edit = Lint.Rule.Repair.Edit<Swift.String, Swift.String>
}
