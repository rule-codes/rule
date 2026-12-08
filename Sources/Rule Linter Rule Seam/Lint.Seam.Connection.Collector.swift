internal import Lint
internal import SwiftSyntax

extension Lint.Seam.Connection {

    internal final class Collector: SyntaxVisitor {
        var found = false

        override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
            if ["SQLite", "ISO.9075"].contains(node.baseType.trimmedDescription), ["Database", "Connection"].contains(node.name.text) {
                found = true
            }
            return .visitChildren
        }
    }
}
