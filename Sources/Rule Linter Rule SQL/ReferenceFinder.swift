internal import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax
import Lint_Place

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
