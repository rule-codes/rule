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
            return Lint.Rule.Observation(
                findings: TestSupportSQLVisitor.found(in: source.tree).map { found in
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

private enum TestSupportSQLVisitor {
}

extension TestSupportSQLVisitor {
    static func found(in tree: some SyntaxProtocol) -> [(node: Syntax, text: Swift::String)] {
        var found: [(node: Syntax, text: Swift::String)] = []
        Lint.Syntax.walk(in: tree) { node in
            if node.as(MacroExpansionExprSyntax.self)?.macroName.text == "sql" {
                found.append((node, "#sql"))
            } else if node.as(FunctionCallExprSyntax.self)?.calledExpression.as(MemberAccessExprSyntax.self)?
                .declName.baseName.text == "execute"
            {
                found.append((node, "execute"))
            }
            return .visitChildren
        }
        return found
    }
}
