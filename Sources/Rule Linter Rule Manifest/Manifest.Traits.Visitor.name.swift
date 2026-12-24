#if Command
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    extension Manifest.Traits.Visitor {
        static func name(_ expression: ExprSyntax) -> Swift::String? {
            if let literal = expression.as(StringLiteralExprSyntax.self) { return manifestStringLiteralText(literal) }
            if let member = expression.as(MemberAccessExprSyntax.self), member.base == nil, member.declName.baseName.text == "defaults" {
                return "default"
            }
            guard let call = expression.as(FunctionCallExprSyntax.self),
                call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "trait",
                let name = call.arguments.first(where: { $0.label?.text == "name" })?.expression.as(StringLiteralExprSyntax.self)
            else { return nil }
            return manifestStringLiteralText(name)
        }
    }
#endif
