#if Command
    import Git
    extension Rule.Source {
        package struct Execution: Sendable {
            private let drivers: [Engine.ID: Engine.Driver]

            package init(drivers: [Engine.Driver]) throws(Error) {
                var registered: [Engine.ID: Engine.Driver] = [:]
                for driver in drivers {
                    guard registered[driver.id] == nil else { throw .duplicate(driver.id) }
                    registered[driver.id] = driver
                }
                self.drivers = registered
            }
        }
    }

    extension Rule.Source.Execution {
        package init(
            process: Rule::Rule.Source.Engine.Process,
            linter: Rule::Rule.Source.Engine.Driver
        ) throws(Error) {
            try self.init(drivers: [.format(process: process), .lint(process: process), linter])
        }
    }

    extension Rule.Source.Execution {

        package func measure(
            _ subject: Rule.Source.Subject,
            profile: Rule.Source.Profile,
            engines selected: Set<Rule.Source.Engine.ID>? = nil
        ) async -> [Rule.Source.Measurement] {
            var measurements: [Rule.Source.Measurement] = []
            let governed = subject.governed.artifacts
            let indicesByKind = Swift.Dictionary(grouping: governed.indices) { governed[$0].kind }
            for engine in profile.engines {
                if let selected, !selected.contains(engine.id) { continue }
                let artifacts = Swift.Set(engine.artifactKinds.flatMap { indicesByKind[$0] ?? [] }).sorted().map { governed[$0] }
                guard let driver = drivers[engine.id] else {
                    measurements.append(
                        .init(
                            engine: engine.id,
                            subject: subject,
                            rules: .init(active: engine.rules, applicable: []),
                            files: artifacts.map(\.path.description),
                            verdict: .unmeasured([
                                .init(
                                    code: "missing-driver",
                                    detail: "no driver registered for \(engine.id.token)"
                                )
                            ])
                        )
                    )
                    continue
                }
                measurements.append(Self.split(await driver.measure(subject, engine), of: subject, engine: engine))
            }
            return measurements.sorted { $0.engine.token < $1.engine.token }
        }

        private static func split(
            _ measurement: Rule.Source.Measurement,
            of subject: Rule.Source.Subject,
            engine: Rule.Source.Profile.Engine
        ) -> Rule.Source.Measurement {
            let prefix = subject.root.hasSuffix("/") ? subject.root : subject.root + "/"
            let declared = subject.artifacts.compactMap {
                artifact -> (path: Swift.String, control: Rule.Source.Artifact.Purpose.Control)? in
                guard case .control(let control) = artifact.purpose else { return nil }
                return (prefix + artifact.path.description, control)
            }
            guard !declared.isEmpty else { return measurement }
            let controlFiles = Swift.Set(declared.map(\.path))
            let governed = { (file: Swift.String?) in !controlFiles.contains(file ?? "") }

            let observations = measurement.observations.filter { governed($0.file) }
            let applicableRules =
                measurement.observations.isEmpty
                ? measurement.rules.applicable
                : measurement.rules.applicable.filter(Swift.Set(observations.filter(\.applicable).map(\.rule)).contains)
            let verdict: Rule.Source.Measurement.Verdict
            let reported: [Rule.Source.Finding]?
            switch measurement.verdict {
            case .findings(let findings):
                reported = findings
                let kept = findings.filter { governed($0.diagnostic.location.file.path?.string) }
                verdict = kept.isEmpty ? .clean : .findings(kept)

            case .clean:
                reported = []
                verdict = .clean

            case .unmeasured, .notRequested:
                reported = nil
                verdict = measurement.verdict
            }

            let evidence: [Rule.Source.Check.Control.Evidence] = declared.filter {
                $0.control.predicate.engine == engine.id
            }.map { declaration in
                let control = declaration.control
                guard let reported else {
                    let reasons: [Rule.Source.Reason] =
                        if case .unmeasured(let unmeasured) = measurement.verdict {
                            unmeasured
                        } else {
                            [.init(code: "control-not-requested", detail: control.identity)]
                        }
                    return .init(
                        identity: control.identity,
                        rule: control.predicate,
                        expectation: control.expectation,
                        actualFindings: 0,
                        verdict: .unmeasured(reasons)
                    )
                }
                let expected: Swift.Int
                switch control.expectation {
                case .clean: expected = 0
                case .findings(let count): expected = count
                }
                let actual = reported.count {
                    $0.rule == control.predicate && $0.diagnostic.location.file.path?.string == declaration.path
                }
                return .init(
                    identity: control.identity,
                    rule: control.predicate,
                    expectation: control.expectation,
                    actualFindings: actual,
                    verdict: actual == expected
                        ? .clean
                        : .findings([
                            .init(
                                code: "control-failed",
                                detail: "\(control.identity): expected \(expected) \(control.predicate.token) findings, found \(actual)"
                            )
                        ])
                )
            }

            return .init(
                engine: measurement.engine,
                subject: measurement.subject,
                rules: .init(active: measurement.rules.active, applicable: applicableRules),
                files: measurement.files.filter { governed($0) },
                observations: observations,
                suppressions: measurement.suppressions.filter { governed($0.diagnostic.location.file.path?.string) },
                repairs: measurement.repairs.filter { governed($0.file) },
                controls: measurement.controls + evidence,
                verdict: verdict
            )
        }

        package func plan(
            _ subject: Rule.Source.Subject,
            profile: Rule.Source.Profile,
            engines selected: Set<Rule.Source.Engine.ID>? = nil
        ) async -> [Rule.Source.Measurement] {
            let measurements = await measure(subject, profile: profile, engines: selected)
            var planned: [Rule.Source.Measurement] = []
            let engines = Swift.Dictionary(profile.engines.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for measurement in measurements {
                guard case .findings = measurement.verdict,
                    measurement.repairs.isEmpty,
                    let driver = drivers[measurement.engine],
                    let engine = engines[measurement.engine],
                    engine.rules.count == 1,
                    let rule = engine.rules.first
                else {
                    planned.append(measurement)
                    continue
                }
                let proposal = await driver.repair(subject, engine)
                let governedPaths = Swift.Set(subject.governed.artifacts.map(\.path.description))
                let artifactsByPath = Swift.Dictionary(grouping: subject.artifacts, by: \.path)
                let prefix = subject.root.hasSuffix("/") ? subject.root : subject.root + "/"
                var repairs: [Rule.Source.Repair.Evidence] = proposal.edits.filter { edit in
                    !edit.path.hasPrefix(prefix)
                        || governedPaths.contains(Swift.String(edit.path.dropFirst(prefix.count)))
                }.map { edit in
                    let disposition: Rule.Source.Repair.Evidence.Disposition =
                        if edit.path.hasPrefix(prefix),
                            let path = Git.Path(rawValue: Swift.String(edit.path.dropFirst(prefix.count))),
                            artifactsByPath[path]?.contains(where: { $0.digest.hex == edit.expected }) == true
                        {
                            .edits([
                                .rewrite(
                                    path: edit.path,
                                    contents: Swift.String(decoding: edit.replacement, as: UTF8.self)
                                )
                            ])
                        } else {
                            .refused(.init(code: "stale-repair-evidence", detail: edit.path))
                        }
                    return .init(file: edit.path, rule: rule, disposition: disposition)
                }
                repairs.append(
                    contentsOf: proposal.refusals.map {
                        .init(file: subject.root, rule: rule, disposition: .refused($0))
                    }
                )
                let repairable = Set(
                    repairs.compactMap { evidence -> Swift.String? in
                        if case .edits = evidence.disposition { return evidence.file }
                        return nil
                    }
                )
                let verdict: Rule.Source.Measurement.Verdict =
                    if case .findings(let findings) = measurement.verdict {
                        .findings(
                            findings.map { finding in
                                guard let file = finding.diagnostic.location.file.path?.string,
                                    repairable.contains(file)
                                else { return finding }
                                return .init(
                                    rule: finding.rule,
                                    diagnostic: finding.diagnostic,
                                    repair: .automatic
                                )
                            }
                        )
                    } else {
                        measurement.verdict
                    }
                planned.append(
                    .init(
                        engine: measurement.engine,
                        subject: measurement.subject,
                        rules: .init(active: measurement.rules.active, applicable: measurement.rules.applicable),
                        files: measurement.files,
                        observations: measurement.observations,
                        suppressions: measurement.suppressions,
                        repairs: repairs,
                        controls: measurement.controls,
                        verdict: verdict
                    )
                )
            }
            return planned.sorted { $0.engine.token < $1.engine.token }
        }
    }
#endif
