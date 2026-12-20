internal import SwiftSyntax

extension Manifest.Traits {
    internal final class Visitor: SyntaxVisitor {
        var declarations: [Declaration] = []

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            guard node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "package",
                let address = node.arguments.first(where: { ["url", "path", "id"].contains($0.label?.text ?? "") }),
                let literal = address.expression.as(StringLiteralExprSyntax.self),
                let text = manifestStringLiteralText(literal),
                let last = node.arguments.last
            else { return .visitChildren }
            var identity = Swift::String(
                (address.label?.text == "id" ? text.split(separator: ".").last : text.split(separator: "/").last) ?? ""
            )
            if identity.hasSuffix(".git") { identity.removeLast(4) }
            var list: List?
            if let array = node.arguments.first(where: { $0.label?.text == "traits" })?.expression.as(ArrayExprSyntax.self) {
                let elements = array.elements.compactMap { element -> Element? in
                    guard let name = Self.name(element.expression) else { return nil }
                    return Element(name: name, text: element.expression.trimmedDescription)
                }
                guard elements.count == array.elements.count else { return .visitChildren }
                list = List(
                    start: array.positionAfterSkippingLeadingTrivia.utf8Offset,
                    end: array.endPositionBeforeTrailingTrivia.utf8Offset,
                    elements: elements
                )
            } else if node.arguments.contains(where: { $0.label?.text == "traits" }) {
                return .visitChildren
            }
            declarations.append(
                .init(identity: identity.lowercased(), end: last.expression.endPositionBeforeTrailingTrivia.utf8Offset, traits: list)
            )
            return .visitChildren
        }
    }
}
