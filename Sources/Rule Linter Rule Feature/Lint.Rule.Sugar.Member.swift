internal import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax
import Lint_Place

extension Lint.Rule.Sugar {
    struct Member {
        let name: Swift::String
        let position: AbsolutePosition
        let declaration: Syntax
        let modifiers: DeclModifierListSyntax
        let attributes: AttributeListSyntax
        let body: CodeBlockItemListSyntax?
        let isProperty: Swift::Bool
    }
}
