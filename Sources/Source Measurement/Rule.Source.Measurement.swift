internal import JSON_Macros

extension Rule.Source {
    @Coded
    public struct Measurement: Sendable {
        public let engine: Engine.ID
        public let subject: Subject
        public let activeRules: [Rule.Source.Check.ID]
        public let applicableRules: [Rule.Source.Check.ID]
        public let files: [Swift.String]
        public let observations: [Rule.Source.Check.Observation]
        public let suppressions: [Finding]
        public let repairs: [Repair.Evidence]
        public let controls: [Rule.Source.Check.Control.Evidence]
        public let verdict: Verdict

        public init(
            engine: Engine.ID,
            subject: Subject,
            activeRules: [Rule.Source.Check.ID],
            applicableRules: [Rule.Source.Check.ID],
            files: [Swift.String],
            observations: [Rule.Source.Check.Observation] = [],
            suppressions: [Finding] = [],
            repairs: [Repair.Evidence] = [],
            controls: [Rule.Source.Check.Control.Evidence] = [],
            verdict: Verdict
        ) {
            self.engine = engine
            self.subject = subject
            self.activeRules = activeRules
            self.applicableRules = applicableRules
            self.files = files.sorted()
            self.observations = observations.sorted {
                ($0.file, $0.rule.token) < ($1.file, $1.rule.token)
            }
            self.suppressions = suppressions.sorted {
                ($0.diagnostic.location.file.id, $0.diagnostic.location.line, $0.rule.token)
                    < ($1.diagnostic.location.file.id, $1.diagnostic.location.line, $1.rule.token)
            }
            self.repairs = repairs.sorted {
                ($0.file, $0.rule.token) < ($1.file, $1.rule.token)
            }
            self.controls = controls.sorted {
                ($0.rule.engine.token, $0.rule.token, $0.identity)
                    < ($1.rule.engine.token, $1.rule.token, $1.identity)
            }
            self.verdict = verdict
        }
    }
}

extension Rule.Source.Measurement {
    public func demoting(
        findingsWhere predicate: (Rule::Rule.Source.Finding) -> Swift.Bool
    ) -> Self {
        guard case .findings(let findings) = verdict else { return self }
        return .init(
            engine: engine,
            subject: subject,
            activeRules: activeRules,
            applicableRules: applicableRules,
            files: files,
            observations: observations,
            suppressions: suppressions,
            repairs: repairs,
            controls: controls,
            verdict: .findings(
                findings.map { $0.diagnostic.severity == .error && predicate($0) ? $0.demoted : $0 }
            )
        )
    }
}

extension Rule.Source.Measurement {
    public func suppressing(
        findingsWhere predicate: (Rule::Rule.Source.Finding) -> Swift.Bool
    ) -> Self {
        guard case .findings(let findings) = verdict else { return self }
        let suppressed = findings.filter(predicate)
        guard !suppressed.isEmpty else { return self }
        let kept = findings.filter { !predicate($0) }
        return .init(
            engine: engine,
            subject: subject,
            activeRules: activeRules,
            applicableRules: applicableRules,
            files: files,
            observations: observations,
            suppressions: suppressions + suppressed,
            repairs: repairs,
            controls: controls,
            verdict: kept.isEmpty ? .clean : .findings(kept)
        )
    }
}
