internal import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax
package import Lint_Place

extension Lint.SQL.Fragment {
    package enum Problem: Sendable, Equatable {
        case statement
        case quoted
        case literal
    }
}
