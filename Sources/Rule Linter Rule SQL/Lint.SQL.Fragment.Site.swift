internal import Lint
internal import Linter_Rule_Scope
package import SwiftSyntax

extension Lint.SQL.Fragment {
    struct Site {
        let macro: Syntax
        let literal: StringLiteralExprSyntax
    }
}
