public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public var `sparing C mirrors`: Lint.Rule {
        sparing { source in Naming.Mirror.spans(in: source.tree, converter: source.converter) }
    }

    public var `sparing C arguments`: Lint.Rule {
        sparing { source in Naming.Boundary.spans(in: source.tree, converter: source.converter) }
    }

    public var `sparing witnesses`: Lint.Rule {
        sparing { source in Naming.Witness.spans(in: source) }
    }

    public var `skipping deprecated`: Lint.Rule {
        sparing { source in Naming.Deprecated.spans(in: source.tree, converter: source.converter) }
    }

    internal func sparing(
        _ spans: @escaping @Sendable (borrowing Lint.Source.Parsed) -> [(start: SourceLocation, end: SourceLocation)]
    ) -> Lint.Rule {
        Lint.Rule(
            id: id,
            default: severity.default,
            suppression: suppression,
            controls: controls,
            observe: { (source: borrowing Lint.Source.Parsed, severity) in
                let observation = self.observe(source, severity)
                guard !observation.findings.isEmpty else { return observation }
                let found = spans(source)
                guard !found.isEmpty else { return observation }
                let file = source.file
                let bounds = found.map { span in
                    (
                        Source.Location.init(fileID: file.name.id, line: Text.Line.Number(UInt(span.start.line)), column: Text.Line.Column(_unchecked: Cardinal(UInt(span.start.column)))).position,
                        Source.Location.init(fileID: file.name.id, line: Text.Line.Number(UInt(span.end.line)), column: Text.Line.Column(_unchecked: Cardinal(UInt(span.end.column)))).position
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
