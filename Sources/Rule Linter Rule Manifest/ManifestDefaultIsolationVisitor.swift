#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `default isolation` = Lint.Rule(.`default isolation`) { source in
            guard manifestIsPackageManifest(source.file.name.id, path: source.path.underlying, text: source.tree.description) else {
                return nil
            }
            let visitor = ManifestDefaultIsolationVisitor(tree: source.tree)
            return visitor.settings.filter { visitor.reachesLibrary($0) }.map { Lint.Rule.Site($0) }
        }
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
#endif
