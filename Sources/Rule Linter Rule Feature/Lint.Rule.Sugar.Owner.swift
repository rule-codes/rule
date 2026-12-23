internal import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax
import Lint_Place

extension Lint.Rule.Sugar {
    enum Owner {
        case actor
        case `protocol`
        case type(Swift::String, named: [Swift::String])
        case `extension`(Swift::String, named: [Swift::String])
    }
}
