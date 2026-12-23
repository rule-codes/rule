#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Idiom.Copy {
        enum Origin: Equatable {
            case parameter
            case value(Swift::String)
        }
    }

    extension Idiom.Copy.Origin {
        init?(of field: TokenSyntax, in expression: ExprSyntax) {
            let name = Lint.Syntax.Identifier.unescaped(field.text)
            if let reference = expression.as(DeclReferenceExprSyntax.self) {
                guard Lint.Syntax.Identifier.unescaped(reference.baseName.text) == name else { return nil }
                self = .parameter
            } else if let member = expression.as(MemberAccessExprSyntax.self), let base = member.base {
                if Lint.Syntax.Identifier.unescaped(member.declName.baseName.text) == name {
                    self = .value(base.trimmedDescription)
                } else {
                    guard base.is(MemberAccessExprSyntax.self), let origin = Self(of: field, in: base) else { return nil }
                    self = origin
                }
            } else if let call = expression.as(FunctionCallExprSyntax.self), call.trailingClosure == nil, call.arguments.count == 1,
                let argument = call.arguments.first, let origin = Self(of: field, in: argument.expression)
            {
                self = origin
            } else {
                return nil
            }
        }
    }
#endif
