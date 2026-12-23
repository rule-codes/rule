#if Command
    extension Rule.Source {
        package struct Report: Sendable {

            package let scope: Scope
            package let profile: Profile.Digest
            package let commitment: Commitment
            package let subjects: [Subject]
            package let references: [Reason]
            package let measurements: [Measurement]
            package let artifacts: [Artifact.Evidence]
            package let controls: [Rule.Source.Check.Control.Evidence]

            package init(
                scope: Scope,
                profile: Profile.Digest,
                commitment: Commitment,
                subjects: [Subject],
                references: [Reason],
                measurements: [Measurement],
                artifacts: [Artifact.Evidence],
                controls: [Rule.Source.Check.Control.Evidence]
            ) {
                self.scope = scope
                self.profile = profile
                self.commitment = commitment
                self.subjects = subjects.sorted { $0.identity < $1.identity }
                self.references = references.sorted { ($0.code, $0.detail) < ($1.code, $1.detail) }
                self.measurements = measurements.sorted {
                    ($0.subject.identity, $0.engine.token) < ($1.subject.identity, $1.engine.token)
                }
                self.artifacts = artifacts.sorted {
                    ($0.subject, $0.artifact.path, $0.predicate.engine.token, $0.predicate.token)
                        < ($1.subject, $1.artifact.path, $1.predicate.engine.token, $1.predicate.token)
                }
                self.controls = controls.sorted {
                    ($0.rule.engine.token, $0.rule.token, $0.identity)
                        < ($1.rule.engine.token, $1.rule.token, $1.identity)
                }
            }
        }
    }

    extension Rule.Source.Report {
        package var errors: Swift.Bool {
            measurements.contains { measurement in
                guard case .findings(let findings) = measurement.verdict else { return false }
                return findings.contains { $0.diagnostic.severity == .error }
            }
                || artifacts.contains { evidence in
                    if case .findings = evidence.verdict { true } else { false }
                }
                || controls.contains { evidence in
                    if case .findings = evidence.verdict { true } else { false }
                }
        }
    }

    extension Rule.Source.Report {
        package var human: Swift.String {
            var lines = [
                "source profile \(profile.hex)",
                "scope: \(scope.rawValue)",
                "subjects: \(subjects.count)",
            ]
            for reason in references {
                lines.append("UNMEASURED reference \(reason.code): \(reason.detail)")
            }
            for measurement in measurements {
                switch measurement.verdict {
                case .clean:
                    lines.append("CLEAN \(measurement.subject.identity) \(measurement.engine.token)")

                case .findings(let findings):
                    lines.append(
                        "FINDINGS \(measurement.subject.identity) \(measurement.engine.token) \(findings.count)"
                    )

                case .unmeasured(let reasons):
                    for reason in reasons {
                        lines.append(
                            "UNMEASURED \(measurement.subject.identity) \(measurement.engine.token) \(reason.code): \(reason.detail)"
                        )
                    }

                case .notRequested:
                    lines.append(
                        "NOT REQUESTED \(measurement.subject.identity) \(measurement.engine.token)"
                    )
                }
            }
            for evidence in artifacts {
                switch evidence.verdict {
                case .clean:
                    lines.append(
                        "CLEAN \(evidence.subject) \(evidence.predicate.engine.token):\(evidence.predicate.token) \(evidence.artifact.path)"
                    )

                case .findings(let reasons):
                    lines.append(
                        "FINDINGS \(evidence.subject) \(evidence.predicate.engine.token):\(evidence.predicate.token) \(evidence.artifact.path) \(reasons.count)"
                    )

                case .unmeasured(let reasons):
                    for reason in reasons {
                        lines.append(
                            "UNMEASURED \(evidence.subject) \(evidence.predicate.engine.token):\(evidence.predicate.token) \(evidence.artifact.path) \(reason.code): \(reason.detail)"
                        )
                    }
                }
            }
            return lines.joined(separator: "\n") + "\n"
        }
    }

    extension Rule.Source.Report {
        package static let schema = 10
    }

    extension Rule.Source.Report: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
