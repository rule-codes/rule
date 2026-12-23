public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `schema migration` = Lint.Rule(.`schema migration`) { source in
        if let lock = Lint.SQL.Migration.lock(beside: source), Lint.SQL.Migration.isLocked(source.path.underlying, by: lock) {
            return nil
        }
        return SchemaMigrationVisitor.found(in: source.tree)
    }
}

private enum SchemaMigrationVisitor {
}

extension SchemaMigrationVisitor {
    static func found(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
        var found: [Lint.Rule.Site] = []
        Lint.Syntax.walk(in: tree) { node in
            if let call = node.as(FunctionCallExprSyntax.self) {
                let name =
                    call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                    ?? call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
                if name == "execute", let argument = call.arguments.first,
                    argument.expression.is(StringLiteralExprSyntax.self)
                {
                    found.append(Lint.Rule.Site(node, found: "This runs a string.", fix: "write it as `#sql(…)`."))
                }
            } else if let macro = node.as(MacroExpansionExprSyntax.self), macro.macroName.text == "sql" {
                let text = macro.arguments.trimmedDescription.uppercased()
                if text.contains("ADD COLUMN"), text.contains("NOT NULL"), !text.contains("ON CONFLICT REPLACE DEFAULT") {
                    found.append(
                        Lint.Rule.Site(
                            node,
                            found: "This adds a `NOT NULL` column and gives the rows that exist no value.",
                            fix: "add `ON CONFLICT REPLACE DEFAULT …`."
                        )
                    )
                }
            }
            return .visitChildren
        }
        return found
    }
}
