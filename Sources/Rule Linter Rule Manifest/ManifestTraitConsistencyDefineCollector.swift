#if Command
    import Lint
    import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    internal func manifestTraitConsistencyDefines(in node: some SyntaxProtocol) -> [Swift::String: Swift::Set<Swift::String>] {
        var defines: [Swift::String: Swift::Set<Swift::String>] = [:]
        for call in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: node) {
            guard call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "define",
                let name = call.arguments.first?.expression.as(StringLiteralExprSyntax.self).flatMap(manifestStringLiteralText),
                let condition = call.arguments.dropFirst().first(where: {
                    $0.label == nil || $0.label?.text == "condition" || $0.label?.text == "to"
                })?.expression.as(FunctionCallExprSyntax.self)
                    ?? call.arguments.last?.expression.as(FunctionCallExprSyntax.self),
                let traits = condition.arguments.first(where: { $0.label?.text == "traits" })?.expression.as(ArrayExprSyntax.self)
            else { continue }
            let names = traits.elements.compactMap {
                $0.expression.as(StringLiteralExprSyntax.self).flatMap(manifestStringLiteralText)
            }
            defines[name, default: []].formUnion(names)
        }
        return defines
    }
#endif
