#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `address as text` = Lint.Rule(.`address as text`) { source in
            Lint.Rule.productSites(source) { place in
                guard !place.test else { return nil }
                return AddressAsTextVisitor.found(in: source.tree).map { found in
                    Lint.Rule.Site(
                        at: found.position,
                        here: "`\(place.target)` writes `\(found.text)` as \(found.place); print it through the route "
                            + "(`Route.x.address`)."
                    )
                }
            }
        }
    }

    private enum AddressAsTextVisitor {
    }

    extension AddressAsTextVisitor {
        static let attributes: Swift::Set<Swift::String> = ["action", "href", "src"]

        static func found(
            in tree: some SyntaxProtocol
        ) -> [(position: AbsolutePosition, text: Swift::String, place: Swift::String)] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).flatMap { node in
                var found: [(position: AbsolutePosition, text: Swift::String, place: Swift::String)] = []
                if node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "attribute",
                    node.arguments.count == 2,
                    let name = node.arguments.first.flatMap({ ProductMarkupVisitor.text($0.expression) }),
                    attributes.contains(name),
                    let value = node.arguments.last,
                    let finding = judge(value.expression, place: "the `\(name)` of an element")
                {
                    found.append(finding)
                }
                let callee = node.calledExpression.trimmedDescription
                if callee == "HTML.a" || callee.hasSuffix(".HTML.a") || callee == "a",
                    let href = node.arguments.first(where: { $0.label?.text == "href" }),
                    let finding = judge(href.expression, place: "the `href` of a link")
                {
                    found.append(finding)
                }
                return found
            }
        }

        private static func judge(
            _ expression: ExprSyntax,
            place: Swift::String
        ) -> (position: AbsolutePosition, text: Swift::String, place: Swift::String)? {
            if let call = expression.as(FunctionCallExprSyntax.self), call.arguments.count == 1,
                let only = call.arguments.first
            {
                return judge(only.expression, place: place)
            }
            let start: StringLiteralExprSyntax?
            if let literal = expression.as(StringLiteralExprSyntax.self) {
                start = literal
            } else if let sequence = expression.as(SequenceExprSyntax.self) {
                let elements = Swift::Array(sequence.elements)
                start =
                    elements.count >= 3 && elements[1].as(BinaryOperatorExprSyntax.self)?.operator.text == "+"
                    ? elements[0].as(StringLiteralExprSyntax.self) : nil
            } else {
                start = nil
            }
            guard let start, let head = start.segments.first?.as(StringSegmentSyntax.self)?.content.text,
                head.hasPrefix("/"), !head.hasPrefix("//")
            else { return nil }
            return (expression.positionAfterSkippingLeadingTrivia, ProductMarkupVisitor.plain(start), place)
        }
    }
#endif
