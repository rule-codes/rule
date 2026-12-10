public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `test support sql` = Lint.Rule(
        id: "test support sql",
        default: .warning,
        controls: [
            .init(
                id: "test support sql statement and execute",
                source: "import SQLite\nfunc seed(_ db: SQLite.Connection) throws {\n"
                    + "  try #sql(\"INSERT INTO notes VALUES (1)\").execute(db)\n}",
                path: "Sources/Census Test Support/Seed.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "test support sql through the contract",
                source: "func seed(_ store: Census.Store) async throws { try await store.add(.fixture) }",
                path: "Sources/Census Test Support/Seed.swift",
                expectation: .clean
            ),
            .init(
                id: "test support sql in a store",
                source: "let all = #sql(\"SELECT 1\")",
                path: "Sources/Census Store/Query.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard Lint.Scope.Target.named(source.path, suffix: " Test Support") else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let visitor = TestSupportSQLVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            return Lint.Rule.Observation(
                findings: visitor.found.map { found in
                    Lint.Scope.record(
                        at: found.node,
                        in: source,
                        severity: severity,
                        identifier: "test support sql",
                        message: "[test support sql] [X7]: a `Test Support` target builds fixtures through the "
                            + "store's contracts and seeds, and writes and runs no SQL itself. `\(found.text)` "
                            + "does; add a seed to the store, and call it."
                    )
                },
                coverage: .measured
            )
        }
    )
}

private final class TestSupportSQLVisitor: SyntaxVisitor {
    var found: [(node: Syntax, text: Swift::String)] = []

    override func visit(_ node: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind {
        if node.macroName.text == "sql" { found.append((Syntax(node), "#sql")) }
        return .visitChildren
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "execute" {
            found.append((Syntax(node), "execute"))
        }
        return .visitChildren
    }
}
