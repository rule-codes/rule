public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// No default MainActor isolation in a library target (rule-codes/issues#14). `.defaultIsolation(MainActor.self)`
    /// makes every declaration of the target `@MainActor`, which pins every consumer of a library to the main actor. A
    /// test target may set it, to check that the library is usable from a main-actor-by-default client; an executable
    /// target has no consumers, so it may set it too. A setting held in a variable is a finding when a library target
    /// or a loop over the package's targets uses that variable.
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
            let visitor = ManifestDefaultIsolationVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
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

internal final class ManifestDefaultIsolationVisitor: SyntaxVisitor {
    var settings: [FunctionCallExprSyntax] = []
    var libraryTargets: [FunctionCallExprSyntax] = []
    var loops: [ForStmtSyntax] = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self) else { return .visitChildren }
        switch member.declName.baseName.text {
        case "defaultIsolation" where node.arguments.first?.expression.trimmedDescription == "MainActor.self":
            settings.append(node)

        case "target":
            libraryTargets.append(node)

        default:
            break
        }
        return .visitChildren
    }

    override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
        if !Self.excludesLibraries(node) { loops.append(node) }
        return .visitChildren
    }

    /// The setting reaches a library target: it is written in one, in a loop over every target, or in a variable
    /// that one of those uses.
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

    /// The loop's `where` clause keeps only test or executable targets.
    private static func excludesLibraries(_ loop: ForStmtSyntax) -> Swift::Bool {
        guard let clause = loop.whereClause?.condition.trimmedDescription else { return false }
        let positive = !clause.contains("!") && !clause.contains("!=")
        return positive && (clause.contains(".test") || clause.contains(".executable"))
    }
}
