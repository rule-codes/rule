#if Command
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Break.Uses {
        final class Visitor: SyntaxVisitor {
            var uses = Rule.Break.Uses()
            private var depth = 0

            init() { super.init(viewMode: .sourceAccurate) }

            override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                guard Rule.Break.Visitor.isSpeed(node) else { return .visitChildren }
                walk(node.calledExpression)
                depth += 1
                walk(node.arguments)
                depth -= 1
                return .skipChildren
            }

            override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
                if depth > 0 { uses.sizes.insert(node.baseName.text) } else { uses.others.insert(node.baseName.text) }
                return .visitChildren
            }

            override func visit(_ node: OptionalBindingConditionSyntax) -> SyntaxVisitorContinueKind {
                if node.initializer == nil { uses.others.insert(node.pattern.trimmedDescription) }
                return .visitChildren
            }
        }
    }
#endif
