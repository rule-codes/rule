internal import SwiftSyntax

/// Finds `Text("…")`, `Label("…", …)` and `Button("…", …)`, also written `SwiftUI.Text`, and the title modifiers
/// `.navigationTitle("…")` and `.help("…")`, whose first, unlabelled argument is a string literal with letters in it.
internal final class ProductWordVisitor: SyntaxVisitor {
    static let modifiers: Swift::Set<Swift::String> = ["navigationTitle", "help"]

    var literals: [(position: AbsolutePosition, callee: Swift::String, text: Swift::String)] = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let callee: Swift::String? =
            if let member = node.calledExpression.as(MemberAccessExprSyntax.self) {
                Self.modifiers.contains(member.declName.baseName.text)
                    ? "." + member.declName.baseName.text
                    : member.base?.trimmedDescription == "SwiftUI" ? member.declName.baseName.text : nil
            } else {
                node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
            }
        guard let callee, ["Text", "Label", "Button"].contains(callee) || callee.hasPrefix("."),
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
