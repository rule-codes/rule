import Institute_CI_Model
import Institute_Model
import Source_Report

extension Institute.CI.Command.Source {
    /// A repository's swift-linter findings may not grow. A strict run
    /// fails when a rule has more findings at the measured commit than at
    /// the baseline commit, both counted by the same runner, so warnings
    /// that never fail on their own can't grow and a rule change never
    /// turns a repository red by itself. Notes are review prompts and
    /// aren't counted.
    ///
    /// Nobody writes a limit: `Baseline` names the commit, and a green run
    /// is the next one.
    enum Ratchet {}
}

extension Institute.CI.Command.Source.Ratchet {
    static let engine = "swift-linter"

    /// The swift-linter findings in `report`, by rule.
    static func counts(_ report: Source_Report::Source.Report) -> [Swift.String: Swift.Int] {
        var findings: [Source_Report::Source.Finding] = []
        for measurement in report.measurements where measurement.engine.token == engine {
            guard case .findings(let measured) = measurement.verdict else { continue }
            findings += measured
        }
        return counts(findings)
    }

    /// `findings` by rule, leaving out notes. A rule whose findings are notes surfaces a review prompt, which
    /// asks a person to look and says nothing is wrong, so it never counts (swift-institute/Issues#272).
    static func counts(_ findings: [Source_Report::Source.Finding]) -> [Swift.String: Swift.Int] {
        var counts: [Swift.String: Swift.Int] = [:]
        for finding in findings where finding.diagnostic.severity != .note {
            counts[finding.rule.token, default: 0] += 1
        }
        return counts
    }

    /// One line for each rule with more findings in `counts` than in
    /// `baseline`, the counts at commit `revision`, sorted by rule.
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
