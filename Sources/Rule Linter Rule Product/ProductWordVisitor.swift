#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum ProductWordVisitor {
    }

    extension ProductWordVisitor {
        static let modifiers: Swift::Set<Swift::String> = ["navigationTitle", "help"]

        static func literals(
            in tree: some SyntaxProtocol
        ) -> [(position: AbsolutePosition, callee: Swift::String, text: Swift::String)] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).compactMap(literal)
        }

        private static func literal(
            _ node: FunctionCallExprSyntax
        ) -> (position: AbsolutePosition, callee: Swift::String, text: Swift::String)? {
            let callee: Swift::String? =
                if let member = node.calledExpression.as(MemberAccessExprSyntax.self) {
                    modifiers.contains(member.declName.baseName.text)
                        ? "." + member.declName.baseName.text
                        : member.base?.trimmedDescription == "SwiftUI" ? member.declName.baseName.text : nil
                } else {
                    node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
                }
            guard let callee, ["Text", "Label", "Button"].contains(callee) || callee.hasPrefix("."),
                let first = node.arguments.first, first.label == nil,
                let literal = first.expression.as(StringLiteralExprSyntax.self)
            else { return nil }
            var text = ""
            for segment in literal.segments {
                if let plain = segment.as(StringSegmentSyntax.self) { text += plain.content.text }
            }
            guard text.contains(where: \.isLetter) else { return nil }
            return (literal.positionAfterSkippingLeadingTrivia, callee, literal.segments.trimmedDescription)
        }
    }
#endif
