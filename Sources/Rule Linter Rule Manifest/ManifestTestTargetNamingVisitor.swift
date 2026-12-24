#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    internal struct ManifestTestTargetNamingVisitor {
        struct Declared {
            let name: Swift::String
            let position: AbsolutePosition
        }

        private(set) var targets: [Declared] = []
        private(set) var testTargets: [Declared] = []
        private(set) var unnamed = false

        init(tree: some SyntaxProtocol) {
            for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
                read(node)
            }
        }

        private mutating func read(_ node: FunctionCallExprSyntax) {
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self) else {
                return
            }
            let factory = member.declName.baseName.text
            let isTest = factory == "testTarget"
            guard isTest || manifestSubjectTargetFactories.contains(factory),
                let argument = node.arguments.first(where: { $0.label?.text == "name" })
            else {
                return
            }
            guard let literal = argument.expression.as(StringLiteralExprSyntax.self),
                let name = manifestStringLiteralText(literal)
            else {
                unnamed = unnamed || isTest
                return
            }
            let declared = Declared(name: name, position: node.positionAfterSkippingLeadingTrivia)
            if isTest {
                testTargets.append(declared)
            } else {
                targets.append(declared)
            }
        }
    }
#endif
