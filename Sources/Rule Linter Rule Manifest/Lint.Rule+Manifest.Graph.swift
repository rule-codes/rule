package import Lint
package import SwiftSyntax

extension Lint.Rule {
    /// The observation of a rule that reads one package manifest's graph: inapplicable outside a manifest, and
    /// unmeasured where the graph meets a shape it cannot read. `findings` gives each finding's position and message.
    package static func manifestGraphObservation(
        _ source: borrowing Lint.Source.Parsed,
        severity: Diagnostic.Severity,
        identifier: Swift::String,
        findings: (ManifestGraph) -> [(position: AbsolutePosition, message: Swift::String)]?
    ) -> Lint.Rule.Observation {
        guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description)
        else {
            return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
        }
        let graph = ManifestGraph(tree: source.tree)
        let coverage: Lint.Rule.Coverage =
            graph.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
        guard let found = findings(graph) else {
            return Lint.Rule.Observation(findings: [], coverage: coverage, applicability: .inapplicable)
        }
        let records = found.map { finding in
            let location = source.converter.location(for: finding.position)
            return Diagnostic.Record(
                location: Source.Location(
                    fileID: source.file.name.id,
                    filePath: source.file.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: identifier,
                message: finding.message
            )
        }
        return Lint.Rule.Observation(findings: records, coverage: coverage)
    }
}
