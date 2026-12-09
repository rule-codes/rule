public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `raw html tag element` = Lint.Rule(
        id: "raw html tag element",
        default: .warning,
        controls: [
            .init(
                id: "raw html tag element input",
                source: #"let x = HTML.Tag.Element<Never>(tag: "input")"#,
                path: "Sources/Product HTML/Page.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "raw html tag element form",
                source: #"let x = HTML.Tag.Element(tag: "form") { "ok" }"#,
                path: "Sources/Product HTML/Page.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "raw html tag element custom element",
                source: #"let x = HTML.Tag.Element(tag: "my-widget") { "ok" }"#,
                path: "Sources/Product HTML/Page.swift",
                expectation: .clean
            ),
            .init(
                id: "raw html tag element typed",
                source: #"let x = HTML.input.hidden(name: "class", value: .init("atom"))"#,
                path: "Sources/Product HTML/Page.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = StructureRawHTMLTagElementVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            visitor.walk(source.tree)
            return visitor.matches
        }
    )
}

@usableFromInline
internal let structureRawHTMLTagElementTypedTags: Set<Swift::String> = [
    "a", "article", "aside", "b", "blockquote", "body", "br", "button",
    "code", "dd", "details", "div", "dl", "dt", "em", "fieldset",
    "figcaption", "figure", "footer", "form", "h1", "h2", "h3", "h4",
    "h5", "h6", "head", "header", "hr", "html", "i", "img", "input",
    "label", "legend", "li", "link", "main", "meta", "nav", "ol",
    "option", "p", "pre", "script", "section", "select", "small",
    "span", "strong", "style", "summary", "table", "tbody", "td",
    "textarea", "tfoot", "th", "thead", "title", "tr", "ul",
]

internal final class StructureRawHTMLTagElementVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []

    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard Self.isRawHTMLTagElementCall(node.calledExpression) else {
            return .visitChildren
        }
        guard
            let first = node.arguments.first,
            first.label?.text == "tag",
            let literal = first.expression.as(StringLiteralExprSyntax.self),
            literal.segments.count == 1,
            let segment = literal.segments.first?.as(StringSegmentSyntax.self)
        else {
            return .visitChildren
        }
        let tag = segment.content.text
        guard structureRawHTMLTagElementTypedTags.contains(tag) else {
            return .visitChildren
        }
        let location = converter.location(for: node.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "raw html tag element",
                message: "[raw html tag element]: use the typed `HTML.\(tag)` element instead of `HTML.Tag.Element(tag: \"\(tag)\")`."
            )
        )
        return .visitChildren
    }

    private static func isRawHTMLTagElementCall(_ expr: ExprSyntax) -> Swift::Bool {
        let base: ExprSyntax =
            if let generic = expr.as(GenericSpecializationExprSyntax.self) {
                generic.expression
            } else {
                expr
            }
        let text = base.trimmedDescription
        return text == "HTML.Tag.Element" || text == "WHATWG.HTML.Tag.Element" || text == "Tag.Element"
    }
}
