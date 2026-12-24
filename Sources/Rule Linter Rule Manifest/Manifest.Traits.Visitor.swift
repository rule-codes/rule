#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    extension Manifest.Traits {
        internal struct Visitor {
            private(set) var declarations: [Declaration] = []

            init(tree: some SyntaxProtocol) {
                for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
                    read(node)
                }
            }

            private mutating func read(_ node: FunctionCallExprSyntax) {
                guard node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "package",
                    let address = node.arguments.first(where: { ["url", "path", "id"].contains($0.label?.text ?? "") }),
                    let literal = address.expression.as(StringLiteralExprSyntax.self),
                    let text = manifestStringLiteralText(literal),
                    let last = node.arguments.last
                else { return }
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
                    guard elements.count == array.elements.count else { return }
                    list = List(
                        start: array.positionAfterSkippingLeadingTrivia.utf8Offset,
                        end: array.endPositionBeforeTrailingTrivia.utf8Offset,
                        elements: elements
                    )
                } else if node.arguments.contains(where: { $0.label?.text == "traits" }) {
                    return
                }
                declarations.append(
                    .init(identity: identity.lowercased(), end: last.expression.endPositionBeforeTrailingTrivia.utf8Offset, traits: list)
                )
            }
        }
    }
#endif
