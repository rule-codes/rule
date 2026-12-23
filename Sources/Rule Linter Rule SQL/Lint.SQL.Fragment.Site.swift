#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    package import SwiftSyntax

    extension Lint.SQL.Fragment {
        struct Site {
            let macro: Syntax
            let literal: StringLiteralExprSyntax
        }
    }
#endif
