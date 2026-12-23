#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Lint.Rule.Sugar {
        static func collect(in tree: SourceFileSyntax) -> [Member] {
            var members: [Member] = []
            Lint.Syntax.walk(in: tree) { node in
                if let node = node.as(FunctionDeclSyntax.self) {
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
                if let node = node.as(VariableDeclSyntax.self) {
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
                if node.is(SubscriptDeclSyntax.self) || node.is(ClosureExprSyntax.self) {
                    return .skipChildren
                }
                return .visitChildren
            }
            return members
        }
    }
#endif
