internal import File_System
public import Lint
public import Linter
import Path

extension Rule.Source.Measurement {
    public static func linter(
        engine: Rule::Rule.Source.Engine.ID,
        subject: Rule::Rule.Source.Subject,
        rules: [Rule::Rule.Source.Check.ID],
        generated: Swift.Set<Swift.String> = [],
        outcome: Lint.Run.Outcome
    ) -> Self {
        let linted = subject.linted(generated: generated)
        guard !linted.isEmpty else {
            return .init(
                engine: engine,
                subject: subject,
                activeRules: rules,
                applicableRules: [],
                files: linted,
                verdict: .unmeasured([.init(code: "zero-files", detail: "no source files")])
            )
        }
        guard !rules.isEmpty else {
            return .init(
                engine: engine,
                subject: subject,
                activeRules: rules,
                applicableRules: [],
                files: linted,
                verdict: .unmeasured([.init(code: "zero-rules", detail: "no active rules")])
            )
        }

        let files = outcome.files.map(\.string)
        var unmeasured: [Rule::Rule.Source.Reason] = []
        let rootPrefix = subject.root.hasSuffix("/") ? subject.root : subject.root + "/"
        let expectedFiles = Swift.Set(linted.map { $0.hasPrefix("/") ? $0 : rootPrefix + $0 })
        if Swift.Set(files) != expectedFiles {
            unmeasured.append(
                .init(
                    code: "file-mismatch",
                    detail: "linter measured \(files.count) files, expected \(expectedFiles.count)"
                )
            )
        }
        let observations: [Rule::Rule.Source.Check.Observation] = outcome.observations.map { obs in
            let coverage: Rule::Rule.Source.Check.Coverage
            switch obs.coverage {
            case .measured:
                coverage = .measured

            case .unmeasured(let reason):
                let mapped = mapReason(reason)
                coverage = .unmeasured(mapped)
                unmeasured.append(mapped)
            }
            return .init(
                file: obs.file.string,
                rule: .init(engine: engine, token: obs.rule.underlying),
                applicable: obs.applicability.isApplicable,
                coverage: coverage
            )
        }

        let repairs: [Rule::Rule.Source.Repair.Evidence] = outcome.repairs.map { proposal in
            let disposition: Rule::Rule.Source.Repair.Evidence.Disposition
            switch proposal.proposal {
            case .edits(let edits):
                disposition = .edits(
                    edits.map { edit in
                        switch edit {
                        case .rewrite(let path, let contents):
                            .rewrite(path: path.underlying, contents: contents)

                        case .create(let path, let contents):
                            .create(path: path.underlying, contents: contents)

                        case .move(let from, let to):
                            .move(from: from.underlying, to: to.underlying)

                        case .delete(let path):
                            .delete(path: path.underlying)
                        }
                    }
                )

            case .unchanged:
                disposition = .unchanged

            case .refused(let reason):
                disposition = .refused(mapReason(reason))
            }
            return .init(
                file: proposal.file.string,
                rule: .init(engine: engine, token: proposal.rule.underlying),
                disposition: disposition
            )
        }

        let repairByKey = Swift.Dictionary(
            uniqueKeysWithValues: repairs.map { ($0.file + "\u{0}" + $0.rule.token, $0) }
        )

        func mapFinding(_ finding: Lint.Finding) -> Rule::Rule.Source.Finding {
            let record = finding.record
            let fileKey = record.location.file.path ?? record.location.file.id
            let key = fileKey + "\u{0}" + record.identifier
            let repair: Rule::Rule.Source.Repair.Capability
            if let evidence = repairByKey[key] {
                switch evidence.disposition {
                case .edits:
                    repair = .automatic

                case .refused(let reason):
                    repair = .unavailable(reason)

                case .unchanged:
                    repair = .unavailable(.init(code: "unchanged", detail: "no edits proposed"))
                }
            } else {
                repair = .unavailable(.init(code: "repair-unavailable", detail: "repair unavailable"))
            }
            return .init(
                rule: .init(engine: engine, token: record.identifier),
                diagnostic: record,
                repair: repair
            )
        }

        let findings = outcome.findings.map(mapFinding)
        let suppressions = outcome.suppressed.map(mapFinding)

        let controls: [Rule::Rule.Source.Check.Control.Evidence] = outcome.controls.map { control in
            let expectation: Rule::Rule.Source.Artifact.Purpose.Control.Expectation =
                switch control.expectation {
                case .clean: .clean
                case .findings(let count): .findings(count)
                }
            let verdict: Rule::Rule.Source.Artifact.Verdict
            switch control.coverage {
            case .measured:
                let expected = control.expectation.count
                verdict =
                    control.actualFindings == expected
                    ? .clean
                    : .findings([
                        .init(
                            code: "control-count",
                            detail: "expected \(expected), received \(control.actualFindings)"
                        )
                    ])

            case .unmeasured(let reason):
                verdict = .unmeasured([mapReason(reason)])
            }
            return .init(
                identity: control.identity.underlying,
                rule: .init(engine: engine, token: control.rule.underlying),
                expectation: expectation,
                actualFindings: control.actualFindings,
                verdict: verdict
            )
        }

        let verdict: Rule::Rule.Source.Measurement.Verdict =
            if !unmeasured.isEmpty {
                .unmeasured(unmeasured)
            } else if findings.isEmpty {
                .clean
            } else {
                .findings(findings)
            }

        return Rule::Rule.Source.Measurement(
            engine: engine,
            subject: subject,
            activeRules: rules,
            applicableRules: outcome.applicable.map { .init(engine: engine, token: $0.underlying) },
            files: files,
            observations: observations,
            suppressions: suppressions,
            repairs: repairs,
            controls: controls,
            verdict: verdict
        )
    }

    private static func mapReason(_ reason: Lint.Rule.Reason) -> Rule::Rule.Source.Reason {
        switch reason {
        case .missingSemanticContext:
            .init(code: "missing-semantic-context", detail: "missing semantic context")

        case .unsupportedSourceShape(let detail):
            .init(code: "unsupported-source-shape", detail: detail)

        case .repairUnavailable:
            .init(code: "repair-unavailable", detail: "repair unavailable")

        case .ambiguousRepair(let detail):
            .init(code: "ambiguous-repair", detail: detail)

        case .other(let code, let detail):
            .init(code: code, detail: detail)
        }
    }
}

extension Rule.Source.Engine.Driver {
    public static func linter(
        bundles: @escaping @Sendable ([Swift.String: Swift.String]) -> [Lint.Rule.Bundle.Baked: [Lint.Rule.Configuration]],
        generated: @escaping @Sendable (Rule::Rule.Source.Subject) -> Swift.Set<Swift.String>
    ) -> Self {
        let id = Rule::Rule.Source.Engine.ID("swift-linter")
        return Self(
            id: id,
            measure: { subject, profile in
                func unmeasured(_ detail: Swift.String) -> Rule::Rule.Source.Measurement {
                    .init(
                        engine: id,
                        subject: subject,
                        activeRules: profile.rules,
                        applicableRules: [],
                        files: subject.linted(generated: generated(subject)),
                        verdict: .unmeasured([
                            .init(code: "in-process-linter-error", detail: detail)
                        ])
                    )
                }
                let profilePath: Path::Path
                do throws(Path::Path.Error) { profilePath = try Path::Path(profile.configurationPath) } catch {
                    return unmeasured("\(error)")
                }
                let lintProfile: Lint.Profile
                do throws(Lint.Profile.Error) { lintProfile = try Lint.Profile.read(at: profilePath) } catch {
                    return unmeasured("\(error)")
                }
                let bakedMap = bundles(profile.environment)
                guard let baked = bakedMap[lintProfile.bundle] else {
                    return .init(
                        engine: id,
                        subject: subject,
                        activeRules: profile.rules,
                        applicableRules: [],
                        files: subject.linted(generated: generated(subject)),
                        verdict: .unmeasured([
                            .init(
                                code: "unknown-bundle",
                                detail: "runner does not bake bundle '\(lintProfile.bundle.token)'"
                            )
                        ])
                    )
                }
                let selected: [Lint.Rule.Configuration]
                do throws(Lint.Profile.Error) { selected = try lintProfile.select(from: baked) } catch {
                    return unmeasured("\(error)")
                }
                let rootPath: File.Path
                do throws(File.Path.Error) { rootPath = try File.Path(subject.root) } catch {
                    return unmeasured("\(error)")
                }
                let listed = Swift.Set(subject.paths(of: .swift))
                let outcome: Lint.Run.Outcome
                do throws(Lint.Run.Error) {
                    outcome = try Lint.Run.run(
                        paths: [rootPath],
                        capturing: .all,
                        configuration: Lint.Configuration { selected },
                        including: { listed.contains($0.underlying) }
                    )
                } catch {
                    return unmeasured("\(error)")
                }
                return Rule::Rule.Source.Measurement.linter(
                    engine: id,
                    subject: subject,
                    rules: profile.rules,
                    generated: generated(subject),
                    outcome: outcome
                )
            },
            repair: { _, _ in
                .init(
                    edits: [],
                    refusals: [.init(code: "unsupported", detail: "linter proposal unavailable")]
                )
            }
        )
    }
}
