public import Lint
internal import SwiftParser
internal import SwiftSyntax

extension Lint.Rule {
    public static let `default trait` = Lint.Rule(
        id: "default trait",
        default: .warning,
        controls: [
            .init(
                id: "default trait declared",
                source: "let package = Package(name: \"Fixture\", traits: ["
                    + ".trait(name: \"Parser\"), .default(enabledTraits: [\"Parser\"])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "default trait none",
                source: "let package = Package(name: \"Fixture\", traits: [.trait(name: \"Parser\")])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "default trait dependency request",
                source: "let package = Package(name: \"Fixture\", dependencies: ["
                    + ".package(url: \"https://github.com/rule-codes/manifest\", "
                    + "branch: \"main\", traits: [.defaults, \"Parser\"])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "default trait outside manifest",
                source: "let trait = Trait.default(enabledTraits: [\"Parser\"])",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in manifestDefaultTraitObservation(source, severity, upstream: nil) }
    )

    public static func `default trait`(upstream: Swift::Set<Swift::String>?) -> Lint.Rule {
        guard let upstream else { return .`default trait` }
        let listed = upstream.sorted().map { "\"\($0)\"" }.joined(separator: ", ")
        let declared = upstream.sorted().map { ".trait(name: \"\($0)\"), " }.joined()
        return Lint.Rule(
            id: Lint.Rule.`default trait`.id,
            default: Lint.Rule.`default trait`.severity.default,
            controls: [
                .init(
                    id: "default trait as upstream",
                    source: "let package = Package(name: \"Fixture\", traits: [\(declared).default(enabledTraits: [\(listed)])])",
                    path: "Package.swift",
                    expectation: .clean
                ),
                .init(
                    id: "default trait beyond upstream",
                    source: "let package = Package(name: \"Fixture\", traits: [\(declared).trait(name: \"Beyond Upstream\"), "
                        + ".default(enabledTraits: [\(listed.isEmpty ? "" : listed + ", ")\"Beyond Upstream\"])])",
                    path: "Package.swift",
                    expectation: .findings(1)
                ),
            ],
            observe: { source, severity in manifestDefaultTraitObservation(source, severity, upstream: upstream) }
        )
    }
}

extension Manifest {
    package static func defaults(in text: Swift::String) -> Swift::Set<Swift::String>? {
        let visitor = ManifestDefaultTraitVisitor(viewMode: .sourceAccurate)
        visitor.walk(Parser.parse(source: text))
        guard visitor.defaults.count == 1, let only = visitor.defaults.first else { return nil }
        return only.traits
    }
}

@usableFromInline
internal let manifestDefaultTraitMessage: Swift::String =
    "[default trait] [PACKAGE-DEFAULT-TRAIT]: a package must not declare default "
    + "traits; every consumer requests the traits it uses explicitly."

private func manifestDefaultTraitObservation(
    _ source: borrowing Lint.Source.Parsed,
    _ severity: Diagnostic.Severity,
    upstream: Swift::Set<Swift::String>?
) -> Lint.Rule.Observation {
    guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else {
        return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
    }
    let visitor = ManifestDefaultTraitVisitor(viewMode: .sourceAccurate)
    visitor.walk(source.tree)
    let message =
        upstream.map { traits in
            manifestDefaultTraitMessage + " A fork may declare only its upstream's default traits: ["
                + traits.sorted().map { "\"\($0)\"" }.joined(separator: ", ") + "]."
        } ?? manifestDefaultTraitMessage
    let findings = visitor.defaults.filter { upstream == nil || $0.traits != upstream }.map { declared in
        let location = source.converter.location(for: declared.position)
        return Diagnostic.Record(
            location: Source.Location(
                fileID: source.file.name.id,
                filePath: source.file.name.path,
                line: Text.Line.Number(UInt(location.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
            ),
            severity: severity,
            identifier: "default trait",
            message: message
        )
    }
    return Lint.Rule.Observation(findings: findings, coverage: .measured)
}

internal final class ManifestDefaultTraitVisitor: SyntaxVisitor {
    var defaults: [(position: AbsolutePosition, traits: Swift::Set<Swift::String>?)] = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            member.declName.baseName.text == "default",
            let enabled = node.arguments.first(where: { $0.label?.text == "enabledTraits" })
        {
            defaults.append((node.positionAfterSkippingLeadingTrivia, Self.literals(enabled.expression)))
        }
        return .visitChildren
    }

    private static func literals(_ expression: ExprSyntax) -> Swift::Set<Swift::String>? {
        guard let array = expression.as(ArrayExprSyntax.self) else { return nil }
        let texts = array.elements.compactMap {
            $0.expression.as(StringLiteralExprSyntax.self).flatMap(manifestStringLiteralText)
        }
        guard texts.count == array.elements.count else { return nil }
        return Swift::Set(texts)
    }
}
