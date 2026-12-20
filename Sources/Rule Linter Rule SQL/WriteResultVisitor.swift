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
            WriteResultVisitor.found(in: source.tree).map { found in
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

private enum WriteResultVisitor {
}

extension WriteResultVisitor {
    static func found(in tree: some SyntaxProtocol) -> [(node: Syntax, detail: Swift::String)] {
        Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).flatMap { node in
            guard node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "write",
                let closure = node.trailingClosure ?? node.arguments.last?.expression.as(ClosureExprSyntax.self)
            else { return [(node: Syntax, detail: Swift::String)]() }
            return inner(closure.statements)
        }
    }

    static func inner(_ statements: CodeBlockItemListSyntax) -> [(node: Syntax, detail: Swift::String)] {
        var found: [(node: Syntax, detail: Swift::String)] = []
        Lint.Syntax.walk(in: statements) { node in
            if node.is(ClosureExprSyntax.self) { return .skipChildren }
            if let statement = node.as(DoStmtSyntax.self), !statement.catchClauses.isEmpty {
                found.append((node, "This `do` catches; let the error leave the closure."))
            } else if let statement = node.as(ReturnStmtSyntax.self) {
                let text = statement.expression?.trimmedDescription ?? ""
                if text.hasPrefix(".success(") || text.hasPrefix(".failure(") || text.hasPrefix("Result")
                    || text.contains("Result<")
                {
                    found.append((node, "This returns a `Result`; return the value, and throw the error."))
                }
            }
            return .visitChildren
        }
        return found
    }
}
