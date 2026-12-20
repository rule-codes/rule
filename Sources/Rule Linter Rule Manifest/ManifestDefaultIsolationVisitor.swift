public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `default isolation` = Lint.Rule(
        id: "default isolation",
        default: .warning,
        controls: [
            .init(
                id: "default isolation library target",
                source: "let package = Package(name: \"Fixture\", targets: ["
                    + ".target(name: \"X\", swiftSettings: [.defaultIsolation(MainActor.self)])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "default isolation test target",
                source: "let package = Package(name: \"Fixture\", targets: ["
                    + ".testTarget(name: \"X Tests\", swiftSettings: [.defaultIsolation(MainActor.self)])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "default isolation outside manifest",
                source: "let settings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let visitor = ManifestDefaultIsolationVisitor(tree: source.tree)
            let findings = visitor.settings.filter { visitor.reachesLibrary($0) }.map { setting in
                let location = source.converter.location(for: setting.positionAfterSkippingLeadingTrivia)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "default isolation",
                    message: "[default isolation]: `.defaultIsolation(MainActor.self)` makes every declaration of a "
                        + "library `@MainActor` and pins every consumer to the main actor. Keep the library "
                        + "nonisolated and let the caller's isolation flow through `nonisolated(nonsending)`; set it "
                        + "only on a test target."
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

internal struct ManifestDefaultIsolationVisitor {
    let settings: [FunctionCallExprSyntax]
    let libraryTargets: [FunctionCallExprSyntax]
    let loops: [ForStmtSyntax]

    init(tree: some SyntaxProtocol) {
        let calls = Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree)
        settings = calls.filter { node in
            node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "defaultIsolation"
                && node.arguments.first?.expression.trimmedDescription == "MainActor.self"
        }
        libraryTargets = calls.filter { node in
            node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "target"
        }
        loops = Lint.Syntax.collect(ForStmtSyntax.self, in: tree, where: { !Self.excludesLibraries($0) })
    }
}

extension ManifestDefaultIsolationVisitor {

    func reachesLibrary(_ setting: FunctionCallExprSyntax) -> Swift::Bool {
        var current = setting.parent
        while let candidate = current {
            if let call = candidate.as(FunctionCallExprSyntax.self),
                let name = call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text,
                ["target", "testTarget", "executableTarget", "macro", "plugin", "binaryTarget", "systemLibrary"].contains(name)
            {
                return name == "target"
            }
            if let loop = candidate.as(ForStmtSyntax.self) { return !Self.excludesLibraries(loop) }
            if let binding = candidate.as(PatternBindingSyntax.self),
                let variable = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text
            {
                let users = libraryTargets.map(Syntax.init) + loops.map(Syntax.init)
                return users.contains { user in
                    user.tokens(viewMode: .sourceAccurate).contains { $0.text == variable }
                }
            }
            current = candidate.parent
        }
        return true
    }

    private static func excludesLibraries(_ loop: ForStmtSyntax) -> Swift::Bool {
        guard let clause = loop.whereClause?.condition.trimmedDescription else { return false }
        let positive = !clause.contains("!") && !clause.contains("!=")
        return positive && (clause.contains(".test") || clause.contains(".executable"))
    }
}
