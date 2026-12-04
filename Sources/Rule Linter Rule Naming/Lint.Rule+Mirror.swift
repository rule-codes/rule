public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// This rule, except that it gives no finding in a declaration that mirrors a foreign C interface
    /// (`Naming.Mirror`): such a name keeps the C interface's spelling. The rule's id, controls, severity and repair
    /// are its own; only its findings in the head of a mirroring declaration, from its first token to its body,
    /// member block or accessors, are left out.
    public var `sparing C mirrors`: Lint.Rule {
        Lint.Rule(
            id: id,
            default: severity.default,
            suppression: suppression,
            controls: controls,
            observe: { (source: borrowing Lint.Source.Parsed, severity) in
                let observation = self.observe(source, severity)
                guard !observation.findings.isEmpty else { return observation }
                let spans = Naming.Mirror.spans(in: source.tree, converter: source.converter)
                guard !spans.isEmpty else { return observation }
                let file = source.file
                let bounds = spans.map { span in
                    (
                        Source.Location(fileID: file.fileID, line: span.start.line, column: span.start.column).position,
                        Source.Location(fileID: file.fileID, line: span.end.line, column: span.end.column).position
                    )
                }
                let kept = observation.findings.filter { finding in
                    !bounds.contains { $0.0 <= finding.location.position && finding.location.position < $0.1 }
                }
                return Lint.Rule.Observation(
                    findings: kept,
                    coverage: observation.coverage,
                    applicability: observation.applicability
                )
            },
            repair: repair
        )
    }
}
