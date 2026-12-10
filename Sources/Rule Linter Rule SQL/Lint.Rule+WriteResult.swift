public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `write result` = Lint.Rule(
        id: "write result",
        default: .warning,
        controls: [
            .init(
                id: "write result catch and result",
                source: """
                    func save(_ note: Note) async throws {
                      try await database.write { db in
                        do { try Note.insert { note }.execute(db) } catch { log(error) }
                        return Result<Void, Failure>.success(())
                      }
                    }
                    """,
                path: "Sources/Census Store/Store.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "write result throws to roll back",
                source: """
                    func save(_ note: Note) async throws {
                      try await database.write { db in try Note.insert { note }.execute(db) }
                      do { try await sync() } catch { log(error) }
                    }
                    """,
                path: "Sources/Census Store/Store.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = WriteResultVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            return visitor.found.map { found in
                Lint.Scope.record(
                    at: found.node,
                    in: source,
                    severity: severity,
                    identifier: "write result",
                    message: "[write result] [Q9]: a `write { }` closure is one transaction that throws to roll "
                        + "back; it returns no `Result` and catches nothing. \(found.detail)"
                )
            }
        }
    )
}

private final class WriteResultVisitor: SyntaxVisitor {
    var found: [(node: Syntax, detail: Swift::String)] = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "write",
            let closure = node.trailingClosure ?? node.arguments.last?.expression.as(ClosureExprSyntax.self)
        else { return .visitChildren }
        let inner = Inner(viewMode: .sourceAccurate)
        inner.walk(closure.statements)
        found += inner.found
        return .visitChildren
    }

    final class Inner: SyntaxVisitor {
        var found: [(node: Syntax, detail: Swift::String)] = []

        override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

        override func visit(_ node: DoStmtSyntax) -> SyntaxVisitorContinueKind {
            if !node.catchClauses.isEmpty {
                found.append((Syntax(node), "This `do` catches; let the error leave the closure."))
            }
            return .visitChildren
        }

        override func visit(_ node: ReturnStmtSyntax) -> SyntaxVisitorContinueKind {
            let text = node.expression?.trimmedDescription ?? ""
            if text.hasPrefix(".success(") || text.hasPrefix(".failure(") || text.hasPrefix("Result")
                || text.contains("Result<")
            {
                found.append((Syntax(node), "This returns a `Result`; return the value, and throw the error."))
            }
            return .visitChildren
        }
    }
}
