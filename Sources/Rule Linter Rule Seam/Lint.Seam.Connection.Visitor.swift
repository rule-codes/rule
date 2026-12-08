internal import Lint
internal import SwiftSyntax

extension Lint.Seam.Connection {

    internal final class Visitor: SyntaxVisitor {
        var sites: [FunctionDeclSyntax] = []

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            if Lint.Seam.Connection.isPublic(node), Lint.Seam.Connection.takesConnection(node),
                !Lint.Seam.Connection.lifecycle.contains(node.name.text), !Lint.Seam.Connection.isAdapter(node),
                !Lint.Seam.Connection.isWitness(node)
            {
                sites.append(node)
            }
            return .skipChildren
        }
    }
}
