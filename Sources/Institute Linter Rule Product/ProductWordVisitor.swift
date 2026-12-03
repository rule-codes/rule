internal import SwiftSyntax

/// Finds `Text("…")` and `Label("…", …)`, also written `SwiftUI.Text`, whose first, unlabelled argument is a
/// string literal with letters in it.
internal final class ProductWordVisitor: SyntaxVisitor {
    var literals: [(position: AbsolutePosition, callee: Swift::String, text: Swift::String)] = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let called = node.calledExpression.as(MemberAccessExprSyntax.self).flatMap { member in
            member.base?.trimmedDescription == "SwiftUI" ? member.declName.baseName.text : nil
        }
        guard let callee = called ?? node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text,
            callee == "Text" || callee == "Label",
            let first = node.arguments.first, first.label == nil,
            let literal = first.expression.as(StringLiteralExprSyntax.self)
        else { return .visitChildren }
        var text = ""
        for segment in literal.segments {
            if let plain = segment.as(StringSegmentSyntax.self) { text += plain.content.text }
        }
        if text.contains(where: \.isLetter) {
            literals.append((literal.positionAfterSkippingLeadingTrivia, callee, literal.segments.trimmedDescription))
        }
        return .visitChildren
    }
}
