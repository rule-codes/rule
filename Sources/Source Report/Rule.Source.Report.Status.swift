extension Rule.Source.Report {
    public enum Status: Swift.Int32, Sendable {
        case clean = 0
        case findings = 1
        case unmeasured = 2

        public init(
            _ report: Rule_Model::Rule.Source.Report,
            expected commitment: Rule_Model::Rule.Source.Report.Commitment
        ) {
            do { _ = try Rule_Model::Rule.Source.Report.Complete(report, expected: commitment) } catch {
                self = .unmeasured
                return
            }
            let engineFindings = report.measurements.contains { measurement in
                if case .findings = measurement.verdict { true } else { false }
            }
            let artifactFindings = report.artifactEvidence.contains { evidence in
                if case .findings = evidence.verdict { true } else { false }
            }
            let controlFindings = report.controlEvidence.contains { evidence in
                if case .findings = evidence.verdict { true } else { false }
            }
            self = engineFindings || artifactFindings || controlFindings ? .findings : .clean
        }
    }
}

extension Rule.Source.Report.Status {

    public var code: Swift.Int32 { rawValue }
}
