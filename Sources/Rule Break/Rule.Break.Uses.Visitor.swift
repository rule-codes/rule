#if Command
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Break.Uses {
        final class Visitor: SyntaxVisitor {
            var uses = Rule.Break.Uses()
            private var depth = 0
            private var within: [Rule.Break.Uses.Caller] = []
            private var hidden: [Swift.String] = []
            private let asides: [Swift.String: [Swift.Bool]]

            init(asides: [Swift.String: [Swift.Bool]] = [:]) {
                self.asides = asides
                super.init(viewMode: .sourceAccurate)
            }

            override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                if let name = node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text, let taken = asides[name],
                    taken.count == node.arguments.count, node.trailingClosure == nil
                {
                    walk(node.calledExpression)
                    for (argument, isAside) in zip(node.arguments, taken) {
                        if isAside { depth += 1 }
                        walk(argument)
                        if isAside { depth -= 1 }
                    }
                    return .skipChildren
                }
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
                if hidden.contains(node.baseName.text) { return .visitChildren }
                uses.callers[node.baseName.text, default: []].insert(within.first { $0 == .hash } ?? within.last { $0 != .other } ?? .other)
                if depth > 0 { uses.aside.insert(node.baseName.text) } else { uses.others.insert(node.baseName.text) }
                return .visitChildren
            }

            override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
                hidden.append(Rule.Break.Declaration.isPrivate(node) ? Rule.Break.Declaration.name(of: node) ?? "" : "")
                return .visitChildren
            }

            override func visitPost(_: VariableDeclSyntax) { hidden.removeLast() }

            override func visit(_ node: PatternBindingSyntax) -> SyntaxVisitorContinueKind {
                uses.edge.add(node)
                return .visitChildren
            }

            override func visit(_ node: IdentifierPatternSyntax) -> SyntaxVisitorContinueKind {
                uses.edge.add(node.identifier.text)
                return .visitChildren
            }

            override func visit(_ node: FunctionParameterSyntax) -> SyntaxVisitorContinueKind {
                uses.edge.add((node.secondName ?? node.firstName).text)
                return .visitChildren
            }

            override func visit(_ node: ClosureParameterSyntax) -> SyntaxVisitorContinueKind {
                uses.edge.add((node.secondName ?? node.firstName).text)
                return .visitChildren
            }

            override func visit(_ node: ClosureShorthandParameterSyntax) -> SyntaxVisitorContinueKind {
                uses.edge.add(node.name.text)
                return .visitChildren
            }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                uses.edge.add(node)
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
