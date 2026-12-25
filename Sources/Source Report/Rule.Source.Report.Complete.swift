#if Command
    import Git
    import Version

    extension Rule.Source.Report {
        package struct Complete: Sendable {
            package let report: Rule::Rule.Source.Report

            package init(
                _ report: Rule::Rule.Source.Report,
                expected commitment: Rule::Rule.Source.Report.Commitment
            ) throws(Error) {
                guard report.scope == .workspace else { throw .partial }
                guard report.references.isEmpty else { throw .references }
                guard report.commitment == commitment else { throw .commitment }
                guard !commitment.subjects.isEmpty else { throw .subjects }
                let identities = commitment.subjects.map(\.identity)
                guard Set(identities).count == identities.count,
                    report.subjects == commitment.subjects
                else { throw .subjects }
                let engineIDs = commitment.engines.map(\.id)
                guard Set(engineIDs).count == engineIDs.count,
                    commitment.engines.allSatisfy({
                        !$0.artifactKinds.isEmpty
                            && Set($0.artifactKinds).count == $0.artifactKinds.count
                    })
                else { throw .commitment }
                let engines = Dictionary(commitment.engines.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                let artifacts = Dictionary(
                    grouping: commitment.subjects.flatMap { subject in
                        subject.artifacts.map { (key: Self.key(subject.identity, $0.path), artifact: $0) }
                    },
                    by: \.key
                ).mapValues { $0.map(\.artifact) }
                let ruleIDs = commitment.rules.map(\.id)
                let committedControls = commitment.rules.flatMap { rule in
                    rule.controls.map { (identity: $0, rule: rule.id) }
                }
                let measuredRuleIDs = Set(commitment.requirements.flatMap(\.rules))
                guard Set(ruleIDs).count == ruleIDs.count,
                    commitment.rules.allSatisfy({ rule in
                        guard let engine = engines[rule.id.engine] else { return false }
                        return engineIDs.contains(rule.id.engine)
                            && Set(rule.controls).count == rule.controls.count
                            && rule.controls.allSatisfy({ !$0.isEmpty })
                            && (!measuredRuleIDs.contains(rule.id)
                                || engine.controlPolicy == .transitionalExternal
                                || !rule.controls.isEmpty)
                    }),
                    Set(committedControls.map(\.identity)).count == committedControls.count
                else { throw .commitment }
                let predicateIDs = commitment.predicates.map(\.id)
                guard Set(predicateIDs).count == predicateIDs.count,
                    commitment.predicates.allSatisfy({
                        !$0.artifactKinds.isEmpty
                            && Set($0.artifactKinds).count == $0.artifactKinds.count
                            && engineIDs.contains($0.id.engine)
                            && ruleIDs.contains($0.id)
                    })
                else { throw .commitment }
                let predicates = Dictionary(
                    commitment.predicates.map { ($0.id, $0) },
                    uniquingKeysWith: { first, _ in first }
                )
                let subjectIDs = Set(identities)
                let requirementKeys = commitment.requirements.map {
                    "\($0.subject)\u{0}\($0.engine.token)"
                }
                guard Set(requirementKeys).count == requirementKeys.count else { throw .commitment }
                for requirement in commitment.requirements {
                    guard subjectIDs.contains(requirement.subject),
                        engineIDs.contains(requirement.engine),
                        !requirement.artifacts.isEmpty,
                        Set(requirement.artifacts).count == requirement.artifacts.count,
                        !requirement.rules.isEmpty,
                        Set(requirement.rules).count == requirement.rules.count,
                        requirement.rules.allSatisfy({ $0.engine == requirement.engine }),
                        requirement.rules.allSatisfy(ruleIDs.contains),
                        let engine = engines[requirement.engine],
                        requirement.artifacts.allSatisfy({ path in
                            artifacts[Self.key(requirement.subject, path)]?
                                .contains(where: { engine.artifactKinds.contains($0.kind) }) == true
                        })
                    else { throw .commitment }
                }
                var predicateArtifactKeys: [Swift.String] = []
                for requirement in commitment.predicateRequirements {
                    guard subjectIDs.contains(requirement.subject),
                        !requirement.artifacts.isEmpty,
                        Set(requirement.artifacts).count == requirement.artifacts.count,
                        !requirement.predicates.isEmpty,
                        Set(requirement.predicates).count == requirement.predicates.count,
                        requirement.predicates.allSatisfy(predicateIDs.contains),
                        requirement.artifacts.allSatisfy({ path in
                            guard let artifact = artifacts[Self.key(requirement.subject, path)]?.first else {
                                return false
                            }
                            return requirement.predicates.allSatisfy { predicateID in
                                predicates[predicateID]?.artifactKinds.contains(artifact.kind) == true
                            }
                        })
                    else { throw .commitment }
                    predicateArtifactKeys.append(
                        contentsOf: requirement.artifacts.map { Self.key(requirement.subject, $0) }
                    )
                }
                guard Set(predicateArtifactKeys).count == predicateArtifactKeys.count else {
                    throw .commitment
                }
                let usedEngines = Set(commitment.requirements.map(\.engine))
                    .union(commitment.predicates.map(\.id.engine))
                let usedRules = Set(commitment.requirements.flatMap(\.rules))
                    .union(commitment.predicateRequirements.flatMap(\.predicates))
                guard usedEngines == Set(engineIDs), usedRules == Set(ruleIDs),
                    Set(commitment.predicateRequirements.flatMap(\.predicates)) == Set(predicateIDs)
                else { throw .commitment }

                let artifactControls = commitment.subjects.flatMap { subject in
                    subject.artifacts.compactMap {
                        artifact
                            -> (
                                identity: Swift.String, rule: Rule::Rule.Source.Check.ID, subject: Swift.String,
                                path: Git.Path
                            )? in
                        guard case .control(let control) = artifact.purpose else { return nil }
                        return (control.identity, control.predicate, subject.identity, artifact.path)
                    }
                }
                let committedKeys = Set(committedControls.map { Self.key($0.identity, $0.rule) })
                let artifactControlsByKey = Dictionary(
                    artifactControls.map { (Self.key($0.identity, $0.rule), $0) },
                    uniquingKeysWith: { first, _ in first }
                )
                guard Set(artifactControls.map(\.identity)).count == artifactControls.count,
                    artifactControlsByKey.keys.allSatisfy(committedKeys.contains),
                    committedControls.filter({ !measuredRuleIDs.contains($0.rule) }).allSatisfy({
                        artifactControlsByKey[Self.key($0.identity, $0.rule)] != nil
                    })
                else { throw .commitment }
                let reportControls = Dictionary(grouping: report.controls) { Self.key($0.identity, $0.rule) }
                guard report.controls.count == committedControls.count,
                    Set(report.controls.map(\.identity)).count == report.controls.count,
                    reportControls.keys.allSatisfy(committedKeys.contains)
                else { throw .coverage("control evidence") }
                let transportedControls = report.measurements.flatMap(\.controls)
                let transported = Dictionary(grouping: transportedControls) { Self.key($0.identity, $0.rule) }
                guard
                    report.controls.filter({ measuredRuleIDs.contains($0.rule) }).allSatisfy({ expected in
                        transported[Self.key(expected.identity, expected.rule)]?
                            .contains(where: { Self.same($0, expected) }) == true
                    }),
                    transportedControls.allSatisfy({ measured in
                        reportControls[Self.key(measured.identity, measured.rule)]?
                            .contains(where: { Self.same(measured, $0) }) == true
                    }),
                    report.measurements.allSatisfy({ measurement in
                        Set(measurement.controls.map(\.identity)).count == measurement.controls.count
                    })
                else { throw .coverage("transported control evidence") }
                for control in committedControls {
                    let evidence = reportControls[Self.key(control.identity, control.rule)] ?? []
                    guard evidence.count == 1, let measured = evidence.first, measured.actualFindings >= 0
                    else { throw .coverage(control.identity) }
                    if let artifactControl = artifactControlsByKey[Self.key(control.identity, control.rule)] {
                        guard
                            let artifact = artifacts[Self.key(artifactControl.subject, artifactControl.path)]?.first,
                            case .control(let declaration) = artifact.purpose,
                            measured.expectation == declaration.expectation
                        else { throw .coverage(control.identity) }
                    }
                    let expectedFindings: Swift.Int
                    switch measured.expectation {
                    case .clean:
                        expectedFindings = 0

                    case .findings(let count):
                        guard count > 0 else { throw .commitment }
                        expectedFindings = count
                    }
                    switch measured.verdict {
                    case .clean:
                        guard measured.actualFindings == expectedFindings else {
                            throw .coverage(control.identity)
                        }

                    case .findings(let reasons):
                        guard measured.actualFindings != expectedFindings, !reasons.isEmpty else {
                            throw .coverage(control.identity)
                        }

                    case .unmeasured:
                        throw .coverage(control.identity)
                    }
                }

                let measurementsBySubject = Dictionary(grouping: report.measurements, by: \.subject.identity)
                let requirementsBySubject = Dictionary(grouping: commitment.requirements, by: \.subject)
                let predicatesByArtifact = Dictionary(
                    grouping: commitment.predicateRequirements.flatMap { requirement in
                        requirement.artifacts.flatMap { path in
                            requirement.predicates.map { (key: Self.key(requirement.subject, path), predicate: $0) }
                        }
                    },
                    by: \.key
                ).mapValues { $0.map(\.predicate) }
                let evidenceByPredicate = Dictionary(grouping: report.artifacts) {
                    Self.key(Self.key($0.subject, $0.artifact.path), $0.predicate)
                }
                for subject in commitment.subjects {
                    let paths = subject.artifacts.map(\.path)
                    guard !paths.isEmpty, Set(paths).count == paths.count,
                        subject.artifacts.allSatisfy({ !$0.digest.hex.isEmpty })
                    else {
                        throw .artifacts(subject.identity)
                    }
                    for artifact in subject.artifacts {
                        if case .generatedPolicy = artifact.purpose,
                            case .authored = artifact.provenance
                        {
                            throw .artifacts(subject.identity)
                        }
                        if case .control(let control) = artifact.purpose,
                            control.identity.isEmpty
                        {
                            throw .artifacts(subject.identity)
                        }
                        guard case .generated(let binding) = artifact.provenance else { continue }
                        guard !binding.owner.identity.isEmpty,
                            subjectIDs.contains(binding.owner.identity),
                            !binding.input.isEmpty,
                            !binding.revision.value.isEmpty,
                            !binding.digest.hex.isEmpty
                        else { throw .artifacts(subject.identity) }
                    }
                    let measurements = measurementsBySubject[subject.identity] ?? []
                    let requirements = requirementsBySubject[subject.identity] ?? []
                    let measurementsByEngine = Dictionary(grouping: measurements, by: \.engine)
                    for requirement in requirements {
                        let artifacts = subject.artifacts.filter {
                            requirement.artifacts.contains($0.path)
                        }
                        let matching = measurementsByEngine[requirement.engine] ?? []
                        guard matching.count == 1, let measurement = matching.first else {
                            throw .engines(subject.identity)
                        }
                        guard measurement.subject == subject else {
                            throw .coverage("\(subject.identity): the measurement names another subject than the commitment")
                        }
                        guard
                            measurement.files
                                == Self.absolute(
                                    artifacts.map { $0.path },
                                    under: subject.root
                                )
                        else {
                            throw .coverage("\(subject.identity): the files measured for \(requirement.engine.token) differ from the files committed")
                        }
                        guard Set(measurement.rules.active) == Set(requirement.rules),
                            measurement.rules.active.count == requirement.rules.count
                        else {
                            throw .coverage("\(subject.identity): the rules active for \(requirement.engine.token) differ from the rules committed")
                        }
                        try Self.validate(measurement)
                    }
                    let requiredEngines = Set(requirements.map(\.engine))
                    guard Set(measurements.map(\.engine)) == requiredEngines else {
                        throw .engines(subject.identity)
                    }

                    let requiredPaths = Set(requirements.flatMap(\.artifacts))
                    for artifact in subject.artifacts {
                        let engineCoverage = requiredPaths.contains(artifact.path)
                        let controlCoverage: Swift.Bool =
                            if case .control(let control) = artifact.purpose {
                                reportControls[Self.key(control.identity, control.predicate)] != nil
                            } else {
                                false
                            }
                        let requiredPredicateIDs = predicatesByArtifact[Self.key(subject.identity, artifact.path)] ?? []
                        guard engineCoverage || controlCoverage || !requiredPredicateIDs.isEmpty else {
                            throw .artifacts(subject.identity)
                        }
                        for predicate in requiredPredicateIDs {
                            let evidence =
                                (evidenceByPredicate[
                                    Self.key(Self.key(subject.identity, artifact.path), predicate)
                                ] ?? []).filter { $0.artifact == artifact }
                            guard evidence.count == 1, let measured = evidence.first else {
                                throw .artifacts(subject.identity)
                            }
                            if case .unmeasured = measured.verdict {
                                throw .artifacts(subject.identity)
                            }
                            switch measured.verdict {
                            case .clean:
                                guard measured.actual == measured.expected else {
                                    throw .artifacts(subject.identity)
                                }

                            case .findings:
                                guard measured.actual != measured.expected else {
                                    throw .artifacts(subject.identity)
                                }

                            case .unmeasured:
                                break
                            }
                            if case .findings(let reasons) = measured.verdict, reasons.isEmpty {
                                throw .artifacts(subject.identity)
                            }
                        }
                    }
                }
                guard report.measurements.count == commitment.requirements.count else {
                    throw .engines("unexpected measurement")
                }
                let expectedEvidence = commitment.subjects.flatMap { subject in
                    subject.artifacts.flatMap { artifact in
                        (predicatesByArtifact[Self.key(subject.identity, artifact.path)] ?? [])
                            .map { (subject.identity, artifact, $0) }
                    }
                }
                guard report.artifacts.count == expectedEvidence.count else {
                    throw .artifacts("unexpected evidence")
                }
                self.report = report
            }
        }
    }

    extension Rule.Source.Report.Complete {
        private static func validate(_ measurement: Rule::Rule.Source.Measurement) throws(Error) {
            let files = measurement.files
            let rules = measurement.rules.active
            let observationKeys = measurement.observations.map {
                Self.key($0.file, $0.rule)
            }
            guard Set(files).count == files.count,
                Set(rules).count == rules.count,
                rules.allSatisfy({ $0.engine == measurement.engine }),
                measurement.observations.count == files.count * rules.count,
                Set(observationKeys).count == observationKeys.count
            else { throw .coverage("\(measurement.subject.identity): file or rule lists repeat, an engine differs, or the observation count is not files times rules") }
            var observed: [Swift.String: Rule::Rule.Source.Check.Observation] = [:]
            observed.reserveCapacity(observationKeys.count)
            for (key, observation) in zip(observationKeys, measurement.observations) {
                observed[key] = observation
            }
            for file in files {
                for rule in rules {
                    guard let observation = observed[Self.key(file, rule)] else {
                        throw .coverage("\(measurement.subject.identity): a file and rule pair has no observation")
                    }
                    guard case .measured = observation.coverage else {
                        throw .coverage("\(measurement.subject.identity): a file and rule pair was not measured")
                    }
                }
            }
            let applicable = Set(
                measurement.observations.compactMap {
                    $0.applicable ? $0.rule : nil
                }
            )
            guard applicable == Set(measurement.rules.applicable),
                measurement.rules.applicable.count == applicable.count,
                measurement.rules.applicable.allSatisfy(rules.contains)
            else { throw .coverage("\(measurement.subject.identity): the applicable rules differ from the observations") }
            let applicableKeys = Set(
                measurement.observations.compactMap {
                    $0.applicable ? Self.key($0.file, $0.rule) : nil
                }
            )
            let suppressionIdentities = measurement.suppressions.map(Self.identity)
            for finding in measurement.suppressions {
                guard let path = finding.diagnostic.location.file.path?.string,
                    applicableKeys.contains(Self.key(path, finding.rule)),
                    !finding.diagnostic.message.isEmpty
                else { throw .coverage("\(measurement.subject.identity): a suppression has no applicable file and rule, or no message") }
            }
            guard Set(suppressionIdentities).count == suppressionIdentities.count else {
                throw .coverage("\(measurement.subject.identity): two suppressions have the same identity")
            }
            let repairKeys = measurement.repairs.map {
                Self.key($0.file, $0.rule)
            }
            for repair in measurement.repairs {
                guard applicableKeys.contains(Self.key(repair.file, repair.rule)) else {
                    throw .coverage("\(measurement.subject.identity): a repair has no applicable file and rule")
                }
            }
            guard Set(repairKeys).count == repairKeys.count else {
                throw .coverage("\(measurement.subject.identity): two repairs have the same file and rule")
            }
            switch measurement.verdict {
            case .clean:
                guard
                    Set(repairKeys)
                        == Set(
                            measurement.suppressions.compactMap { finding in
                                finding.diagnostic.location.file.path.map { path in
                                    Self.key(path.string, finding.rule)
                                }
                            }
                        )
                else { throw .coverage("\(measurement.subject.identity): a clean verdict whose repairs differ from its suppressions") }

            case .findings(let findings):
                let findingIdentities = findings.map(Self.identity)
                guard !findings.isEmpty,
                    Set(findingIdentities).count == findingIdentities.count,
                    findings.allSatisfy({ finding in
                        guard let path = finding.diagnostic.location.file.path?.string else { return false }
                        return applicableKeys.contains(Self.key(path, finding.rule))
                            && !finding.diagnostic.message.isEmpty
                    }),
                    Set(repairKeys)
                        == Set(
                            (findings + measurement.suppressions).compactMap { finding in
                                finding.diagnostic.location.file.path.map {
                                    Self.key($0.string, finding.rule)
                                }
                            }
                        )
                else {
                    throw .coverage(
                        "\(measurement.subject.identity): a findings verdict that is empty, repeats a finding, names a file and rule not applicable, or whose repairs differ from its findings"
                    )
                }

            case .unmeasured(let reasons):
                guard !reasons.isEmpty,
                    reasons.allSatisfy({ !$0.code.isEmpty && !$0.detail.isEmpty })
                else { throw .coverage("\(measurement.subject.identity): an unmeasured verdict with no reason or an empty reason") }
                throw .coverage("\(measurement.subject.identity): an unmeasured verdict")

            case .notRequested:
                throw .coverage("\(measurement.subject.identity): a verdict that was not requested")
            }
        }

        private static func key(_ name: Swift.String, _ rule: Rule::Rule.Source.Check.ID) -> Swift.String {
            name + "\u{0}" + rule.engine.token + "\u{0}" + rule.token
        }

        private static func key(_ subject: Swift.String, _ path: Git.Path) -> Swift.String {
            subject + "\u{0}" + path.description
        }

        private static func identity(_ finding: Rule::Rule.Source.Finding) -> Swift.String {
            let location = finding.diagnostic.location
            return [
                finding.rule.engine.token,
                finding.rule.token,
                location.file.path?.string ?? location.file.id,
                location.line.description,
                location.column.description,
                finding.diagnostic.identifier,
                finding.diagnostic.message,
            ].joined(separator: "\u{0}")
        }

        private static func same(
            _ lhs: Rule::Rule.Source.Check.Control.Evidence,
            _ rhs: Rule::Rule.Source.Check.Control.Evidence
        ) -> Swift.Bool {
            lhs.identity == rhs.identity
                && lhs.rule == rhs.rule
                && lhs.expectation == rhs.expectation
                && lhs.actualFindings == rhs.actualFindings
                && same(lhs.verdict, rhs.verdict)
        }

        private static func same(
            _ lhs: Rule::Rule.Source.Artifact.Verdict,
            _ rhs: Rule::Rule.Source.Artifact.Verdict
        ) -> Swift.Bool {
            switch (lhs, rhs) {
            case (.clean, .clean):
                true

            case (.findings(let left), .findings(let right)):
                left == right

            case (.unmeasured(let left), .unmeasured(let right)):
                left == right

            default:
                false
            }
        }

        private static func absolute(
            _ paths: [Git.Path],
            under root: Swift.String
        ) -> [Swift.String] {
            paths.map { path in
                root.hasSuffix("/") ? root + path.description : root + "/" + path.description
            }.sorted()
        }
    }
#endif
