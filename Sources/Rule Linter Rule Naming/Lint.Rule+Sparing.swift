public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// This rule, except that it gives no finding in a declaration that mirrors a foreign C interface
    /// (`Naming.Mirror`): such a name keeps the C interface's spelling. Only its findings in the head of a mirroring
    /// declaration, from its first token to its body, member block or accessors, are left out.
    public var `sparing C mirrors`: Lint.Rule {
        sparing { source in Naming.Mirror.spans(in: source.tree, converter: source.converter) }
    }

    /// This rule, except that it gives no finding on a value handed straight to a C function (`Naming.Boundary`):
    /// a `rawValue` passed as an argument of a call qualified by a platform C module, and a parameter passed itself
    /// as one, each by itself or through a type conversion. Only those findings are left out.
    public var `sparing C arguments`: Lint.Rule {
        sparing { source in Naming.Boundary.spans(in: source.tree, converter: source.converter) }
    }

    /// This rule, except that it gives no finding in a declaration that satisfies a requirement of a protocol its
    /// type conforms to (`Naming.Witness`): a witness keeps the requirement's spelling and types. Only its findings
    /// in the head of the witness, from its first token to its body, member block or accessors, are left out.
    public var `sparing witnesses`: Lint.Rule {
        sparing { source in Naming.Witness.spans(in: source) }
    }

    /// This rule, except that it gives no finding in a declaration marked `@available(*, deprecated, …)`, its body
    /// and members included (`Naming.Deprecated`). Only `forwarder` reports such a declaration.
    public var `skipping deprecated`: Lint.Rule {
        sparing { source in Naming.Deprecated.spans(in: source.tree, converter: source.converter) }
    }

    /// This rule without its findings that lie in one of the spans `spans` finds in a file. Its id, severity,
    /// suppression, controls and repair are its own. The spans are found only in a file where the rule finds.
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

extension Array where Element == Lint.Rule.Configuration {
    /// Every rule of these but `forwarder`, skipping deprecated declarations.
    public var `skipping deprecated`: Self {
        map { configuration in
            guard configuration.rule.id != "forwarder" else { return configuration }
            return Lint.Rule.Configuration(
                rule: configuration.rule.`skipping deprecated`,
                mode: configuration.mode,
                severity: configuration.severity
            )
        }
    }
}
