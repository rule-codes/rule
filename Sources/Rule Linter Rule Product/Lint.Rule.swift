internal import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    /// The observation of a product rule over one source file: inapplicable where `findings` gives `nil` (a file in
    /// no target, or a target the rule does not judge).
    internal static func productObservation(
        _ source: borrowing Lint.Source.Parsed,
        severity: Diagnostic.Severity,
        identifier: Swift::String,
        findings: (ProductPlace) -> [(position: AbsolutePosition, message: Swift::String)]?
    ) -> Lint.Rule.Observation {
        guard !Lint.Scope.File.isManifest(source.path), let place = ProductPlace(source), let found = findings(place)
        else {
            return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
        }
        return Lint.Rule.Observation(
            findings: found.map { finding in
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
            },
            coverage: .measured
        )
    }
}
