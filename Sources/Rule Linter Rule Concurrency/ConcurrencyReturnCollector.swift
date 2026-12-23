#if Command
    import Lint
    import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func concurrencyReturnExpressions(in root: some SyntaxProtocol) -> [ExprSyntax] {
        Lint.Syntax.collect(
            ReturnStmtSyntax.self,
            in: root,
            skipping: { $0.is(ClosureExprSyntax.self) || $0.is(FunctionDeclSyntax.self) }
        ).compactMap(\.expression)
    }
#endif
