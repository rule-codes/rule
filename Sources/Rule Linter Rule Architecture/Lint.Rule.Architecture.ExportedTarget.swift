public import Lint
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `exported target` = Lint.Rule(
        id: "exported target",
        default: .warning,
        controls: [
            .init(
                id: "exported target without a package",
                source: "@_exported public import Owner_Part",
                path: "Sources/Owner/exports.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "exported target test",
                source: "@_exported public import Owner_Part",
                path: "Tests/Owner Tests/exports.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard let sources = ManifestPackageSources.of(source),
                let owner = sources.target(containing: ManifestPackageSources.relative(source)),
                owner.kind == .regular
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            guard owner.name == sources.graph.primaryTarget?.name else {
                return Lint.Rule.Observation(findings: [], coverage: .measured)
            }
            var targets: [Swift::String: Swift::String] = [:]
            for target in sources.graph.targets where target.kind != .test && target.name != owner.name {
                targets[architectureExportedTargetModule(target.name)] = target.name
            }
            let visitor = ArchitectureExportedTargetVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter,
                owner: owner.name,
                targets: targets
            )
            visitor.walk(source.tree)
            return Lint.Rule.Observation(findings: visitor.matches, coverage: .measured)
        }
    )
}

internal func architectureExportedTargetModule(_ target: Swift::String) -> Swift::String {
    Swift::String(target.map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") ? $0 : "_" })
}

internal final class ArchitectureExportedTargetVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let owner: Swift::String
    let targets: [Swift::String: Swift::String]
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        owner: Swift::String,
        targets: [Swift::String: Swift::String]
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.owner = owner
        self.targets = targets
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        guard
            let attribute = node.attributes.lazy.compactMap({ $0.as(AttributeSyntax.self) })
                .first(where: { $0.attributeName.trimmedDescription == "_exported" }),
            let module = node.path.first?.name.identifier?.name,
            let target = targets[module]
        else { return .skipChildren }
        let location = converter.location(for: attribute.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "exported target",
                message: "[exported target]: the root target of a package declares the package's namespace and "
                    + "re-exports none of its other targets; the part targets depend on it. `\(owner)` re-exports "
                    + "`\(target)`. Remove the re-export; a consumer imports the part it uses."
            )
        )
        return .skipChildren
    }
}
