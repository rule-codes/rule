#if Command
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Break.Uses {
        final class Visitor: SyntaxVisitor {
            var uses = Rule.Break.Uses()
            private var depth = 0
            private var within: [Rule.Break.Uses.Caller] = []

            init() { super.init(viewMode: .sourceAccurate) }

            override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                guard Rule.Break.Visitor.isSpeed(node) else { return .visitChildren }
                walk(node.calledExpression)
                depth += 1
                walk(node.arguments)
                depth -= 1
                return .skipChildren
            }

            override func visit(_ node: LabeledExprSyntax) -> SyntaxVisitorContinueKind {
                guard node.label?.text == "debugDescription" else { return .visitChildren }
                depth += 1
                walk(node.expression)
                depth -= 1
                return .skipChildren
            }

            override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
                uses.callers[node.baseName.text, default: []].insert(within.first { $0 == .hash } ?? within.last { $0 != .other } ?? .other)
                if depth > 0 { uses.aside.insert(node.baseName.text) } else { uses.others.insert(node.baseName.text) }
                return .visitChildren
            }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                let name = node.name.text
                let takesHasher = Rule.Break.Owner.takesHasher(node)
                if takesHasher, node.body != nil, !Rule.Break.Declaration.isShared(node) { uses.hashers.insert(name) } else { uses.shared.insert(name) }
                within.append(Rule.Break.Owner.isHash(node) ? .hash : takesHasher ? .function(name) : .other)
                return .visitChildren
            }

            override func visitPost(_: FunctionDeclSyntax) { within.removeLast() }

            override func visit(_ node: OptionalBindingConditionSyntax) -> SyntaxVisitorContinueKind {
                if node.initializer == nil { uses.others.insert(node.pattern.trimmedDescription) }
                return .visitChildren
            }
        }
    }
#endif
