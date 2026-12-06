internal import SwiftSyntax

extension Naming.Deprecated {

    internal final class Finder: SyntaxVisitor {
        var spans: [Range<AbsolutePosition>] = []

        private func check(_ node: some WithAttributesSyntax) -> SyntaxVisitorContinueKind {
            guard Naming.Deprecated.marks(node.attributes) else { return .visitChildren }
            spans.append(node.positionAfterSkippingLeadingTrivia..<node.endPositionBeforeTrailingTrivia)
            return .skipChildren
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: DeinitializerDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: AssociatedTypeDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: EnumCaseDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: MacroDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }
    }
}
