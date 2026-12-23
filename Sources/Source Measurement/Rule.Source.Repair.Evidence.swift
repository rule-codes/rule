internal import JSON_Macros

extension Rule.Source.Repair {
    @Coded
    package struct Evidence: Hashable, Sendable {
        package let file: Swift.String
        package let rule: Rule::Rule.Source.Check.ID
        package let disposition: Disposition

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
                let file = finding.diagnostic.location.file.path?.string,
                keys.insert(file + "\u{0}" + finding.rule.engine.token + "\u{0}" + finding.rule.token)
                    .inserted
            else { continue }
            evidence.append(.init(file: file, rule: finding.rule, disposition: .refused(reason)))
        }
        return evidence
    }
}

extension Rule.Source.Repair.Evidence {
    package typealias Edit = Lint.Rule.Repair.Edit<Swift.String, Swift.String>
}
