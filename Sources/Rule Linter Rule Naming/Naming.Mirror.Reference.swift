internal import SwiftSyntax

extension Naming.Mirror {
    internal final class Reference: SyntaxVisitor {
        let name: Swift::String
        var found = false

        init(name: Swift::String) {
            self.name = name
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
            if Naming.Mirror.spelling(node.declName.baseName) == name,
                let base = node.base?.as(DeclReferenceExprSyntax.self),
                Naming.Mirror.modules.contains(base.baseName.text)
            {
                found = true
            }
            return found ? .skipChildren : .visitChildren
        }

        override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
            if Naming.Mirror.spelling(node.name) == name,
                let base = node.baseType.as(IdentifierTypeSyntax.self),
                Naming.Mirror.modules.contains(base.name.text)
            {
                found = true
            }
            return found ? .skipChildren : .visitChildren
        }
    }
}
