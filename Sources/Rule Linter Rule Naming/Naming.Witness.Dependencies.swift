internal import File_System
internal import Lint
internal import Linter_Rule_Scope
internal import SwiftParser
internal import SwiftSyntax
internal import Synchronization

extension Naming.Witness {

    internal final class Dependencies: SyntaxVisitor {
        var urls: [Swift::String] = []
        var paths: [Swift::String] = []

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                member.declName.baseName.text == "package"
            else { return .visitChildren }
            for argument in node.arguments {
                guard let label = argument.label?.text, label == "url" || label == "path",
                    let literal = argument.expression.as(StringLiteralExprSyntax.self),
                    let value = literal.representedLiteralValue
                else { continue }
                if label == "url" { urls.append(value) } else { paths.append(value) }
            }
            return .visitChildren
        }
    }
}
