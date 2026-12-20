internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

enum ReferenceFinder {
}

extension ReferenceFinder {
    static func references(
        named name: Swift::String,
        after position: AbsolutePosition,
        in body: some SyntaxProtocol
    ) -> [DeclReferenceExprSyntax] {
        Lint.Syntax.collect(
            DeclReferenceExprSyntax.self,
            in: body,
            where: { node in
                node.baseName.text == name && node.position > position
            }
        )
    }
}
