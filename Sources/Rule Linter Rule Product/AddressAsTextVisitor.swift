public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `address as text` = Lint.Rule(
        id: "address as text",
        default: .warning,
        controls: [
            .init(
                id: "address as text form action",
                source: "let form = form { fields }.attribute(\"action\", \"/account/passkey/rename\")",
                path: "Sources/Identity HTML/Passkey.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "address as text link joined with a query",
                source: "let link = HTML.a(href: .init(value: \"/sign-in?\" + query(context))) { words.signIn }",
                path: "Sources/Identity HTML/Header.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "address as text through the route",
                source: "let form = form { fields }.attribute(\"action\", Route.renamePasskey.address)\n"
                    + "let home = HTML.a(href: .init(value: Route.home.address)) { words.home }",
                path: "Sources/Identity HTML/Passkey.swift",
                expectation: .clean
            ),
            .init(
                id: "address as text another site",
                source: "let link = HTML.a(href: .init(value: \"https://rule.codes/repositories\")) { words.fleet }\n"
                    + "let font = link { }.attribute(\"href\", \"//fonts.example.com/inter.css\")",
                path: "Sources/Identity HTML/Footer.swift",
                expectation: .clean
            ),
            .init(
                id: "address as text in tests",
                source: "let form = form { fields }.attribute(\"action\", \"/account/passkey/rename\")",
                path: "Tests/Identity HTML Tests/Passkey Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "address as text") { place in
                guard !place.test else { return nil }
                return AddressAsTextVisitor.found(in: source.tree).map { found in
                    (
                        found.position,
                        "[address as text]: a site prints its own addresses through its http-router router, so "
                            + "a path changed in the router changes every link and form. `\(place.target)` writes "
                            + "`\(found.text)` as \(found.place); print it through the route (`Route.x.address`)."
                    )
                }
            }
        }
    )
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
