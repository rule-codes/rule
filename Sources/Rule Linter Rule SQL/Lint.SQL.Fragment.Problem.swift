#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Lint.SQL.Fragment {
        package enum Problem: Sendable, Equatable {
            case statement
            case quoted
            case literal
        }
    }
#endif
