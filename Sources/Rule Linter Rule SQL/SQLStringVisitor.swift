#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `sql string` = Lint.Rule(.`sql string`) { source in
            SQLStringVisitor.literals(in: source.tree).map { Site($0) }
        }
    }

    internal enum SQLStringVisitor {
    }

    extension SQLStringVisitor {
        static func literals(in tree: some SyntaxProtocol) -> [StringLiteralExprSyntax] {
            Lint.Syntax.collect(
                StringLiteralExprSyntax.self,
                in: tree,
                where: { node in
                    !Lint.SQL.Statement.isDirectArgumentOfSQLMacro(node)
                        && Lint.SQL.Statement.leads(Lint.SQL.Statement.text(of: node))
                }
            )
        }
    }
#endif
