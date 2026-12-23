#if Command
    import Rule
    import Source_Report

    extension Rule.CI.Command.Source {
        enum Ratchet {}
    }

    extension Rule.CI.Command.Source.Ratchet {
        static let engine = "swift-linter"

        static func counts(_ report: Rule::Rule.Source.Report) -> [Swift.String: Swift.Int] {
            var findings: [Rule::Rule.Source.Finding] = []
            for measurement in report.measurements where measurement.engine.token == engine {
                guard case .findings(let measured) = measurement.verdict else { continue }
                findings += measured
            }
            return counts(findings)
        }

        static func counts(_ findings: [Rule::Rule.Source.Finding]) -> [Swift.String: Swift.Int] {
            var counts: [Swift.String: Swift.Int] = [:]
            for finding in findings where finding.diagnostic.severity != .note {
                counts[finding.rule.token, default: 0] += 1
            }
            return counts
        }

        static func overruns(
            repository: Swift.String,
            counts: [Swift.String: Swift.Int],
            baseline: [Swift.String: Swift.Int],
            at revision: Swift.String
        ) -> [Swift.String] {
            counts.keys.sorted().compactMap { rule in
                let count = counts[rule] ?? 0
                let before = baseline[rule] ?? 0
                guard count > before else { return nil }
                return "ratchet: \(repository) has \(count) `\(rule)` findings, \(before) at \(revision.prefix(7)). A rule's count doesn't rise."
            }
        }
    }
#endif
