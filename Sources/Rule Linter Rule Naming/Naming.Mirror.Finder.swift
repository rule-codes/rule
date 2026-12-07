internal import SwiftSyntax

extension Naming.Mirror {
    /// The declarations that use a C declaration of their own name.
    internal final class Finder: SyntaxVisitor {
        var spans: [Range<AbsolutePosition>] = []

        private func mirror(_ node: some SyntaxProtocol, name: TokenSyntax, uses: [Syntax?], end: AbsolutePosition) {
            let spelling = Naming.Mirror.spelling(name)
            guard !spelling.isEmpty else { return }
            let reference = Reference(name: spelling)
            for use in uses.compactMap({ $0 }) where !reference.found {
                reference.walk(use)
            }
            guard reference.found else { return }
            spans.append(node.positionAfterSkippingLeadingTrivia..<end)
        }

        override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
            guard node.bindings.count == 1, let binding = node.bindings.first,
                let pattern = binding.pattern.as(IdentifierPatternSyntax.self)
            else { return .visitChildren }
            mirror(
                node,
                name: pattern.identifier,
                uses: [
                    binding.initializer.map(Syntax.init), binding.typeAnnotation.map(Syntax.init),
                    binding.accessorBlock.map(Syntax.init),
                ],
                end: binding.accessorBlock?.position ?? node.endPositionBeforeTrailingTrivia
            )
            return .visitChildren
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            mirror(
                node,
                name: node.name,
                uses: [Syntax(node.signature), node.body.map(Syntax.init)],
                end: node.body?.position ?? node.endPositionBeforeTrailingTrivia
            )
            return .visitChildren
        }

        override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
            mirror(node, name: node.name, uses: [Syntax(node.initializer)], end: node.endPositionBeforeTrailingTrivia)
            return .visitChildren
        }

        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            mirror(
                node,
                name: node.name,
                uses: [node.inheritanceClause.map(Syntax.init), Syntax(node.memberBlock)],
                end: node.memberBlock.position
            )
            return .visitChildren
        }

        override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
            mirror(
                node,
                name: node.name,
                uses: [node.inheritanceClause.map(Syntax.init), Syntax(node.memberBlock)],
                end: node.memberBlock.position
            )
            return .visitChildren
        }

        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            mirror(
                node,
                name: node.name,
                uses: [node.inheritanceClause.map(Syntax.init), Syntax(node.memberBlock)],
                end: node.memberBlock.position
            )
            return .visitChildren
        }
    }
}
