internal import Lint
internal import SwiftSyntax

final class ReferenceFinder: SyntaxVisitor {
    let name: Swift::String
    let after: AbsolutePosition
    var references: [DeclReferenceExprSyntax] = []

    init(name: Swift::String, after: AbsolutePosition) {
        self.name = name
        self.after = after
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
        if node.baseName.text == name, node.position > after { references.append(node) }
        return .visitChildren
    }
}
