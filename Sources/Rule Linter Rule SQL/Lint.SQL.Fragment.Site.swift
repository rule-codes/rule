internal import Lint
internal import Lint_Rule_Scope
package import SwiftSyntax
import Lint_Place

extension Lint.SQL.Fragment {
    struct Site {
        let macro: Syntax
        let literal: StringLiteralExprSyntax
    }
}
