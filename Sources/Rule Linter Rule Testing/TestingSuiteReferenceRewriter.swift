#if Command
    internal import Lint
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    internal final class TestingSuiteReferenceRewriter: SyntaxRewriter {
        let dissolved: Swift::Set<[Swift::String]>
        let nested: Swift::Set<Swift::String>
        let name: Swift::String
        var isAmbiguous: Swift::Bool = false

        init(dissolved: Swift::Set<[Swift::String]>, name: Swift::String) {
            self.dissolved = dissolved
            self.nested = Swift::Set(dissolved.filter { $0.count > 1 }.compactMap(\.last))
            self.name = "`\(name)`"
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: MemberAccessExprSyntax) -> ExprSyntax {
            if let chain = TestingUntimedTestSignal.chain(ExprSyntax(node)), dissolved.contains(chain.map(Manifest.Test.plain)) {
                return renamed(leading: node.leadingTrivia, trailing: node.trailingTrivia)
            }
            guard let base = node.base else { return ExprSyntax(node) }
            return ExprSyntax(node.with(\.base, visit(base)))
        }

        override func visit(_ node: DeclReferenceExprSyntax) -> ExprSyntax {
            let text = Manifest.Test.plain(node.baseName.text)
            if dissolved.contains([text]) { return renamed(leading: node.leadingTrivia, trailing: node.trailingTrivia) }
            if nested.contains(text) { isAmbiguous = true }
            return ExprSyntax(node)
        }

        override func visit(_ node: MemberTypeSyntax) -> TypeSyntax {
            if dissolved.contains(TestingUntimedTestVisitor.components(node.trimmedDescription)) {
                return TypeSyntax(identifier(leading: node.leadingTrivia, trailing: node.trailingTrivia))
            }
            return super.visit(node)
        }

        override func visit(_ node: IdentifierTypeSyntax) -> TypeSyntax {
            if node.parent?.is(AttributeSyntax.self) == true { return TypeSyntax(node) }
            let text = Manifest.Test.plain(node.name.text)
            if dissolved.contains([text]) {
                return TypeSyntax(identifier(leading: node.leadingTrivia, trailing: node.trailingTrivia))
            }
            if nested.contains(text) { isAmbiguous = true }
            return super.visit(node)
        }

        private func renamed(leading: Trivia, trailing: Trivia) -> ExprSyntax {
            ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier(name, leadingTrivia: leading, trailingTrivia: trailing)))
        }

        private func identifier(leading: Trivia, trailing: Trivia) -> IdentifierTypeSyntax {
            IdentifierTypeSyntax(name: .identifier(name, leadingTrivia: leading, trailingTrivia: trailing))
        }
    }
#endif
