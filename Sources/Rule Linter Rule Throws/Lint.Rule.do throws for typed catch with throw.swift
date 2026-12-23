#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `do throws for typed catch with throw` = Lint.Rule(.`do throws for typed catch with throw`) { source in
            Lint.Syntax.collect(DoStmtSyntax.self, in: source.tree, where: throwsDoCatchTypedThrowErases)
                .map { Lint.Rule.Site($0) }
        }
    }

    internal func throwsDoCatchTypedThrowErases(_ node: DoStmtSyntax) -> Swift::Bool {
        guard node.throwsClause == nil, !node.catchClauses.isEmpty else { return false }
        let nested: (Syntax) -> Swift::Bool = { $0.is(DoStmtSyntax.self) || $0.is(ClosureExprSyntax.self) }
        return Lint.Syntax.contains(ThrowStmtSyntax.self, in: node.body, skipping: nested)
            && !Lint.Syntax.contains(
                TryExprSyntax.self,
                in: node.body,
                skipping: nested,
                where: { $0.questionOrExclamationMark == nil }
            )
    }
#endif
