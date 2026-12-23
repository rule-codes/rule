#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func throwsClosureCatchPropagates(_ body: some SyntaxProtocol) -> Swift::Bool {
        var found = false
        Lint.Syntax.walk(in: body) { node in
            if found || node.is(ClosureExprSyntax.self) { return .skipChildren }
            if node.is(ThrowStmtSyntax.self) {
                found = true
                return .skipChildren
            }
            if let attempt = node.as(TryExprSyntax.self) {
                if attempt.questionOrExclamationMark == nil { found = true }
                return .skipChildren
            }
            return .visitChildren
        }
        return found
    }
#endif
