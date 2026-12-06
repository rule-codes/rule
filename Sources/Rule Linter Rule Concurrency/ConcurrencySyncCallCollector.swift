import Lint
internal import SwiftSyntax

/// The names that `.sync` is called on in a type: `queue` for `queue.sync { }` and `self.queue.sync { }`.
internal final class ConcurrencySyncCallCollector: SyntaxVisitor {
    var bases: Swift::Set<Swift::String> = []

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        guard node.declName.baseName.text == "sync", let base = node.base else { return .visitChildren }
        if let reference = base.as(DeclReferenceExprSyntax.self) {
            bases.insert(reference.baseName.text)
        } else if let member = base.as(MemberAccessExprSyntax.self), member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "self" {
            bases.insert(member.declName.baseName.text)
        }
        return .visitChildren
    }
}
