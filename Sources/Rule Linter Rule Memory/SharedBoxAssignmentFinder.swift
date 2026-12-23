#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum SharedBoxAssignmentFinder {
    }

    extension SharedBoxAssignmentFinder {

        static func found(in root: some SyntaxProtocol) -> Swift::Bool {
            var found = false
            Lint.Syntax.walk(in: root) { node in
                if found { return .skipChildren }
                if let infix = node.as(InfixOperatorExprSyntax.self),
                    infix.operator.is(AssignmentExprSyntax.self),
                    isSelfMember(infix.leftOperand), isSharedCall(infix.rightOperand)
                {
                    found = true
                    return .skipChildren
                }
                if let sequence = node.as(SequenceExprSyntax.self) {
                    let elements = Swift::Array(sequence.elements)
                    for index in elements.indices.dropFirst().dropLast()
                    where elements[index].is(AssignmentExprSyntax.self)
                        && isSelfMember(elements[index - 1]) && isSharedCall(elements[index + 1])
                    {
                        found = true
                        return .skipChildren
                    }
                }
                return .visitChildren
            }
            return found
        }

        private static func isSelfMember(_ expression: ExprSyntax) -> Swift::Bool {
            guard let member = expression.as(MemberAccessExprSyntax.self) else { return false }
            return member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "self"
        }

        private static func isSharedCall(_ expression: ExprSyntax) -> Swift::Bool {
            guard let call = expression.as(FunctionCallExprSyntax.self) else { return false }
            return call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Shared"
        }
    }
#endif
