#if Command
    internal import SwiftSyntax

    internal enum `Cardinal Constructor Visitor` {
    }

    extension `Cardinal Constructor Visitor` {
        static func accessor(of node: FunctionCallExprSyntax) -> Swift::String? {
            guard calleeTypeName(node.calledExpression) == "Cardinal", node.trailingClosure == nil,
                node.arguments.count == 1, let argument = node.arguments.first, argument.label == nil,
                let literal = argument.expression.as(IntegerLiteralExprSyntax.self)
            else { return nil }
            switch literal.literal.text {
            case "0": return "zero"
            case "1": return "one"
            default: return nil
            }
        }

        static func calleeTypeName(_ expr: ExprSyntax) -> Swift::String? {
            if let ref = expr.as(DeclReferenceExprSyntax.self) {
                return ref.baseName.text
            }
            if let generic = expr.as(GenericSpecializationExprSyntax.self) {
                return calleeTypeName(generic.expression)
            }
            if let member = expr.as(MemberAccessExprSyntax.self) {
                if member.declName.baseName.text == "init", let base = member.base {
                    return calleeTypeName(base)
                }
                return member.declName.baseName.text
            }
            return nil
        }
    }
#endif
