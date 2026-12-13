import Lint
internal import SwiftSyntax

internal final class ManifestTraitConsistencyDefineCollector: SyntaxVisitor {
    var defines: [Swift::String: Swift::Set<Swift::String>] = [:]

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "define",
            let name = node.arguments.first?.expression.as(StringLiteralExprSyntax.self).flatMap(manifestStringLiteralText),
            let condition = node.arguments.dropFirst().first(where: {
                $0.label == nil || $0.label?.text == "condition" || $0.label?.text == "to"
            })?.expression.as(FunctionCallExprSyntax.self)
                ?? node.arguments.last?.expression.as(FunctionCallExprSyntax.self),
            let traits = condition.arguments.first(where: { $0.label?.text == "traits" })?.expression.as(ArrayExprSyntax.self)
        else { return .visitChildren }
        let names = traits.elements.compactMap {
            $0.expression.as(StringLiteralExprSyntax.self).flatMap(manifestStringLiteralText)
        }
        defines[name, default: []].formUnion(names)
        return .visitChildren
    }
}
