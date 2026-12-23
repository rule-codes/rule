#if Command
    extension Rule.Source.Report {
        package enum Status: Swift.Int32, Sendable {
            case clean = 0
            case findings = 1
            case unmeasured = 2

            package init(
                _ report: Rule::Rule.Source.Report,
                expected commitment: Rule::Rule.Source.Report.Commitment
            ) {
                do { _ = try Rule::Rule.Source.Report.Complete(report, expected: commitment) } catch {
                    self = .unmeasured
                    return
                }
                let engineFindings = report.measurements.contains { measurement in
                    if case .findings = measurement.verdict { true } else { false }
                }
                let artifactFindings = report.artifacts.contains { evidence in
                    if case .findings = evidence.verdict { true } else { false }
                }
                let controlFindings = report.controls.contains { evidence in
                    if case .findings = evidence.verdict { true } else { false }
                }
                self = engineFindings || artifactFindings || controlFindings ? .findings : .clean
            }
        }
    }

    extension Rule.Source.Report.Status {

        package var code: Swift.Int32 { rawValue }
    }
#endif
