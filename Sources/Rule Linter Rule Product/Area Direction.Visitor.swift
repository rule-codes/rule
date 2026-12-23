#if Command
    internal import SwiftSyntax

    extension `Area Direction` {
        internal final class Visitor: SyntaxVisitor {
            private let root: Swift::String
            private let later: Swift::Set<Swift::String>
            private var qualified: [(position: AbsolutePosition, area: Swift::String)] = []
            private var bare: [(position: AbsolutePosition, area: Swift::String)] = []
            private var declared: Swift::Set<Swift::String> = []

            private init(root: Swift::String, later: Swift::Set<Swift::String>) {
                self.root = root
                self.later = later
                super.init(viewMode: .sourceAccurate)
            }

            static func found(
                in tree: SourceFileSyntax,
                root: Swift::String,
                later: Swift::Set<Swift::String>
            ) -> [(position: AbsolutePosition, area: Swift::String)] {
                let visitor = Visitor(root: root, later: later)
                visitor.walk(tree)
                return (visitor.qualified + visitor.bare.filter { !visitor.declared.contains($0.area) })
                    .sorted { $0.position < $1.position }
            }

            override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
                let base =
                    node.baseType.as(IdentifierTypeSyntax.self)?.name.text
                    ?? node.baseType.as(MemberTypeSyntax.self)?.name.text
                if base == root, later.contains(node.name.text) {
                    qualified.append((node.positionAfterSkippingLeadingTrivia, node.name.text))
                }
                return .visitChildren
            }

            override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
                let base =
                    node.base?.as(DeclReferenceExprSyntax.self)?.baseName.text
                    ?? node.base?.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                let name = node.declName.baseName.text
                if base == root, later.contains(name) {
                    qualified.append((node.positionAfterSkippingLeadingTrivia, name))
                }
                return .visitChildren
            }

            override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
                name(node.name)
                return .visitChildren
            }

            override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
                let member = node.parent?.as(MemberAccessExprSyntax.self)
                if member?.declName.id != node.id { name(node.baseName) }
                return .visitChildren
            }

            private func name(_ token: TokenSyntax) {
                guard later.contains(token.text) else { return }
                bare.append((token.positionAfterSkippingLeadingTrivia, token.text))
            }

            override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
                declare(node.name)
            }

            override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
                declare(node.name)
            }

            override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
                declare(node.name)
            }

            override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
                declare(node.name)
            }

            override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
                declare(node.name)
            }

            override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
                declare(node.name)
            }

            override func visit(_ node: GenericParameterSyntax) -> SyntaxVisitorContinueKind {
                declare(node.name)
            }

            private func declare(_ token: TokenSyntax) -> SyntaxVisitorContinueKind {
                declared.insert(token.text)
                return .visitChildren
            }
        }
    }
#endif
