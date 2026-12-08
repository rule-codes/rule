internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule.Sugar {
    final class Collector: SyntaxVisitor {
        var members: [Member] = []

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            members.append(
                Member(
                    name: node.name.text,
                    position: node.funcKeyword.positionAfterSkippingLeadingTrivia,
                    declaration: Syntax(node),
                    modifiers: node.modifiers,
                    attributes: node.attributes,
                    body: node.body?.statements,
                    isProperty: false
                )
            )
            return .skipChildren
        }

        override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
            for binding in node.bindings {
                guard let block = binding.accessorBlock, let getter = Lint.Rule.Sugar.getter(block),
                    let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text
                else { continue }
                members.append(
                    Member(
                        name: name,
                        position: node.bindingSpecifier.positionAfterSkippingLeadingTrivia,
                        declaration: Syntax(node),
                        modifiers: node.modifiers,
                        attributes: node.attributes,
                        body: getter,
                        isProperty: true
                    )
                )
            }
            return .skipChildren
        }

        override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

        override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    }
}
