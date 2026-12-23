#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum ReturnVisitor {
    }

    extension ReturnVisitor {
        static func found(in statements: some SyntaxProtocol) -> Swift::Bool {
            Lint.Syntax.contains(
                ReturnStmtSyntax.self,
                in: statements,
                skipping: { node in
                    node.is(ClosureExprSyntax.self) || node.is(FunctionDeclSyntax.self)
                        || node.is(AccessorBlockSyntax.self)
                },
                where: { $0.expression != nil }
            )
        }
    }
#endif
