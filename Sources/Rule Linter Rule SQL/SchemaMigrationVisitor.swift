public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `schema migration` = Lint.Rule(
        id: "schema migration",
        default: .warning,
        controls: [
            .init(
                id: "schema migration string and bare not null",
                source: """
                    import SQLite
                    let v2 = Version { db in
                      try db.execute(sql: "CREATE TABLE notes (id INTEGER PRIMARY KEY)")
                      try #sql("ALTER TABLE notes ADD COLUMN title TEXT NOT NULL").execute(db)
                    }
                    """,
                path: "Sources/Census Schema/V2.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "schema migration sql with a default",
                source: """
                    import SQLite
                    let v2 = Version { db in
                      try #sql("ALTER TABLE notes ADD COLUMN title TEXT NOT NULL ON CONFLICT REPLACE DEFAULT ''").execute(db)
                    }
                    """,
                path: "Sources/Census Schema/V2.swift",
                expectation: .clean
            ),
            .init(
                id: "schema migration outside a schema target",
                source: "let text = \"ALTER TABLE notes ADD COLUMN title TEXT NOT NULL\"",
                path: "Sources/Census/Notes.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard Lint.Scope.Target.named(source.path, suffix: " Schema"), !Lint.Scope.Target.isTest(source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            if let lock = Lint.SQL.Migration.lock(beside: source),
                Lint.SQL.Migration.isLocked(source.path.underlying, by: lock)
            {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            return Lint.Rule.Observation(
                findings: SchemaMigrationVisitor.found(in: source.tree).map { found in
                    Lint.Scope.record(
                        at: found.node,
                        in: source,
                        severity: severity,
                        identifier: "schema migration",
                        message: "[schema migration] [Q3]: a migration is written with `#sql`, and a column added "
                            + "with `NOT NULL` says what the table's rows take, `ON CONFLICT REPLACE DEFAULT …`. "
                            + found.detail
                    )
                },
                coverage: .measured
            )
        }
    )
}

private enum SchemaMigrationVisitor {
}

extension SchemaMigrationVisitor {
    static func found(in tree: some SyntaxProtocol) -> [(node: Syntax, detail: Swift::String)] {
        var found: [(node: Syntax, detail: Swift::String)] = []
        Lint.Syntax.walk(in: tree) { node in
            if let call = node.as(FunctionCallExprSyntax.self) {
                let name =
                    call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                    ?? call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
                if name == "execute", let argument = call.arguments.first,
                    argument.expression.is(StringLiteralExprSyntax.self)
                {
                    found.append((node, "This runs a string; write it as `#sql(…)`."))
                }
            } else if let macro = node.as(MacroExpansionExprSyntax.self), macro.macroName.text == "sql" {
                let text = macro.arguments.trimmedDescription.uppercased()
                if text.contains("ADD COLUMN"), text.contains("NOT NULL"), !text.contains("ON CONFLICT REPLACE DEFAULT") {
                    found.append((node, "This adds a `NOT NULL` column with no `ON CONFLICT REPLACE DEFAULT`."))
                }
            }
            return .visitChildren
        }
        return found
    }
}
