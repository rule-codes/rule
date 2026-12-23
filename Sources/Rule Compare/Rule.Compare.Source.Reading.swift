#if Command
    import Rule
    import SwiftSyntax

    extension Rule.Compare.Source {
        final class Reading: SyntaxVisitor {
            var found = Rule.Compare.Declaration.References()

            private func type(_ text: Swift.String) {
                let path = Rule.Compare.Source.Visitor.path(text)
                guard path.first?.first?.isUppercase == true else { return }
                found.types.insert(path.joined(separator: "."))
            }

            override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
                type(node.name.text)
                return .visitChildren
            }

            override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
                type(node.trimmedDescription)
                return .visitChildren
            }

            override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
                type(node.baseName.text)
                return .visitChildren
            }

            override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
                found.members.insert(node.declName.baseName.text)
                if node.declName.baseName.text.first?.isUppercase == true { type(node.trimmedDescription) }
                return .visitChildren
            }

            override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                let callee = node.calledExpression
                let name =
                    callee.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                    ?? callee.as(DeclReferenceExprSyntax.self)?.baseName.text
                if let name { found.calls.insert(.init(name: name, labels: node.arguments.map { $0.label?.text ?? "_" })) }
                return .visitChildren
            }
        }
    }
#endif
