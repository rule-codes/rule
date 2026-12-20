public import Lint
internal import Linter_Rule_Scope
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
            let findings = Lint.Syntax.collect(ImportDeclSyntax.self, in: source.tree).compactMap { node -> Diagnostic.Record? in
                guard
                    let attribute = node.attributes.lazy.compactMap({ $0.as(AttributeSyntax.self) })
                        .first(where: { $0.attributeName.trimmedDescription == "_exported" }),
                    let module = node.path.first?.name.identifier?.name,
                    let target = targets[module]
                else { return nil }
                return source.record(
                    at: attribute.positionAfterSkippingLeadingTrivia,
                    severity: severity,
                    identifier: "exported target",
                    message: "[exported target]: the root target of a package declares the package's namespace and "
                        + "re-exports none of its other targets; the part targets depend on it. `\(owner.name)` re-exports "
                        + "`\(target)`. Remove the re-export; a consumer imports the part it uses."
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

internal func architectureExportedTargetModule(_ target: Swift::String) -> Swift::String {
    Swift::String(target.map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") ? $0 : "_" })
}
