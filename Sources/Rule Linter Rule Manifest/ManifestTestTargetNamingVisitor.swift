internal import Lint
internal import SwiftSyntax

internal final class ManifestTestTargetNamingVisitor: SyntaxVisitor {
    struct Declared {
        let name: Swift::String
        let position: AbsolutePosition
    }

    var targets: [Declared] = []
    var testTargets: [Declared] = []
    var unnamed = false

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self) else {
            return .visitChildren
        }
        let factory = member.declName.baseName.text
        let isTest = factory == "testTarget"
        guard isTest || manifestSubjectTargetFactories.contains(factory),
            let argument = node.arguments.first(where: { $0.label?.text == "name" })
        else {
            return .visitChildren
        }
        guard let literal = argument.expression.as(StringLiteralExprSyntax.self),
            let name = manifestStringLiteralText(literal)
        else {
            unnamed = unnamed || isTest
            return .visitChildren
        }
        let declared = Declared(name: name, position: node.positionAfterSkippingLeadingTrivia)
        if isTest {
            testTargets.append(declared)
        } else {
            targets.append(declared)
        }
        return .visitChildren
    }
}
