internal import SwiftSyntax

extension Naming.Boundary {
    /// The arguments of the C calls of a file.
    internal final class Finder: SyntaxVisitor {
        var tokens: [TokenSyntax] = []

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            guard Naming.Boundary.isC(node) else { return .visitChildren }
            for argument in node.arguments {
                let (value, conversions) = Naming.Boundary.core(of: argument.expression)
                if let access = value.as(MemberAccessExprSyntax.self), access.base != nil,
                    access.declName.baseName.text == "rawValue"
                {
                    tokens.append(access.declName.baseName)
                    tokens.append(contentsOf: conversions)
                } else if let reference = value.as(DeclReferenceExprSyntax.self),
                    let parameter = Naming.Boundary.parameter(named: reference.baseName.text, at: Syntax(node))
                {
                    tokens.append(parameter.firstName)
                }
            }
            return .visitChildren
        }
    }
}
