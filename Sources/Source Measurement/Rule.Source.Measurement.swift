#if Command
    package import JSON

    extension Rule.Source {
        package struct Measurement: Sendable {
            package let engine: Engine.ID
            package let subject: Subject
            package let rules: Rules
            package let files: [Swift.String]
            package let observations: [Rule.Source.Check.Observation]
            package let suppressions: [Finding]
            package let repairs: [Repair.Evidence]
            package let controls: [Rule.Source.Check.Control.Evidence]
            package let verdict: Verdict

            package init(
                engine: Engine.ID,
                subject: Subject,
                rules: Rules,
                files: [Swift.String],
                observations: [Rule.Source.Check.Observation] = [],
                suppressions: [Finding] = [],
                repairs: [Repair.Evidence] = [],
                controls: [Rule.Source.Check.Control.Evidence] = [],
                verdict: Verdict
            ) {
                self.engine = engine
                self.subject = subject
                self.rules = rules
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
        package func demoting(
            findingsWhere predicate: (Rule::Rule.Source.Finding) -> Swift.Bool
        ) -> Self {
            guard case .findings(let findings) = verdict else { return self }
            return .init(
                engine: engine,
                subject: subject,
                rules: rules,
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
        package func suppressing(
            findingsWhere predicate: (Rule::Rule.Source.Finding) -> Swift.Bool
        ) -> Self {
            guard case .findings(let findings) = verdict else { return self }
            let suppressed = findings.filter(predicate)
            guard !suppressed.isEmpty else { return self }
            let kept = findings.filter { !predicate($0) }
            return .init(
                engine: engine,
                subject: subject,
                rules: rules,
                files: files,
                observations: observations,
                suppressions: suppressions + suppressed,
                repairs: repairs,
                controls: controls,
                verdict: kept.isEmpty ? .clean : .findings(kept)
            )
        }
    }

    extension Rule.Source.Measurement: JSON.Coded {
        package static var coder: Coder { Coder() }
    }
#endif
