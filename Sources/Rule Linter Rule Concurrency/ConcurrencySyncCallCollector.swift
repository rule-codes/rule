#if Command
    import Lint
    import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func concurrencySyncBases(in root: some SyntaxProtocol) -> Swift::Set<Swift::String> {
        var bases: Swift::Set<Swift::String> = []
        for node in Lint.Syntax.collect(MemberAccessExprSyntax.self, in: root) {
            guard node.declName.baseName.text == "sync", let base = node.base else { continue }
            if let reference = base.as(DeclReferenceExprSyntax.self) {
                bases.insert(reference.baseName.text)
            } else if let member = base.as(MemberAccessExprSyntax.self), member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "self" {
                bases.insert(member.declName.baseName.text)
            }
        }
        return bases
    }
#endif
