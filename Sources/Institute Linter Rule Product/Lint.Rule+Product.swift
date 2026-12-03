internal import Institute_Linter_Rule_Manifest
internal import Lint
internal import Linter_Rule_Scope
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
                        fileID: source.file.fileID,
                        filePath: source.file.filePath,
                        line: location.line,
                        column: location.column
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
