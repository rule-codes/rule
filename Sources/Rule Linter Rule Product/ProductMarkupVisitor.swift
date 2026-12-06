internal import SwiftSyntax

/// Finds markup, styles and drawings written as text: `HTML.Raw(...)`, a string literal that holds CSS or a tag, and
/// a literal class name given to `.attribute("class", ...)`.
internal final class ProductMarkupVisitor: SyntaxVisitor {
    var found: [(position: AbsolutePosition, text: Swift::String)] = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let callee = node.calledExpression.trimmedDescription
        if callee == "HTML.Raw" || callee.hasSuffix(".HTML.Raw") {
            found.append((node.positionAfterSkippingLeadingTrivia, "`HTML.Raw`"))
            return .skipChildren
        }
        if node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "attribute",
            node.arguments.count == 2,
            node.arguments.first.map({ Self.text($0.expression) == "class" }) ?? false,
            let value = node.arguments.last, value.expression.is(StringLiteralExprSyntax.self)
        {
            found.append((value.positionAfterSkippingLeadingTrivia, "a class name as a literal string"))
            return .skipChildren
        }
        return .visitChildren
    }

    /// A text joined with `+` from string literals is judged once, as one text.
    override func visit(_ node: SequenceExprSyntax) -> SyntaxVisitorContinueKind {
        let elements = Swift::Array(node.elements)
        guard elements.count >= 3,
            elements.enumerated().allSatisfy({ index, element in
                index % 2 == 0
                    ? element.is(StringLiteralExprSyntax.self)
                    : element.as(BinaryOperatorExprSyntax.self)?.operator.text == "+"
            })
        else { return .visitChildren }
        let text = elements.compactMap { $0.as(StringLiteralExprSyntax.self).map(Self.plain) }.joined()
        judge(text, at: node.positionAfterSkippingLeadingTrivia)
        return .skipChildren
    }

    override func visit(_ node: StringLiteralExprSyntax) -> SyntaxVisitorContinueKind {
        judge(Self.plain(node), at: node.positionAfterSkippingLeadingTrivia)
        return .skipChildren
    }

    private func judge(_ text: Swift::String, at position: AbsolutePosition) {
        if Self.markup(text) {
            found.append((position, "markup in a string literal"))
        } else if Self.css(text) {
            found.append((position, "CSS in a string literal"))
        }
    }

    /// The literal's text without its interpolations.
    static func plain(_ node: StringLiteralExprSyntax) -> Swift::String {
        var text = ""
        for segment in node.segments {
            if let plain = segment.as(StringSegmentSyntax.self) { text += plain.content.text } else { text += " " }
        }
        return text
    }

    static func text(_ expression: ExprSyntax) -> Swift::String? {
        expression.as(StringLiteralExprSyntax.self).map(plain)
    }

    /// Whether `text` holds a tag: the name of an HTML or SVG element after `<`, as a closing tag `</p>`, a
    /// self-closing `<br/>`, a tag with an attribute `<svg width="1">`, or `<p>` whose `</p>` follows. A placeholder
    /// such as `<commit>` or `<path>` in a command's help is not a tag.
    static func markup(_ text: Swift::String) -> Swift::Bool {
        let characters = Swift::Array(text)
        var index = 0
        while index < characters.count {
            defer { index += 1 }
            guard characters[index] == "<" else { continue }
            var start = index + 1
            if start < characters.count, characters[start] == "/" { start += 1 }
            var end = start
            while end < characters.count, characters[end].isLowercase || (end > start && characters[end].isNumber) {
                end += 1
            }
            guard end > start, end < characters.count else { continue }
            let name = Swift::String(characters[start..<end])
            guard Self.elements.contains(name) else { continue }
            let closing = start > index + 1
            switch characters[end] {
            case "/": return true
            case ">": if closing || text.contains("</" + name + ">") { return true }

            case " ":
                let rest = characters[end...].prefix { $0 != ">" && $0 != "<" }
                if rest.contains("="), end + rest.count < characters.count, characters[end + rest.count] == ">" {
                    return true
                }

            default: continue
            }
        }
        return false
    }

    /// The names of HTML and SVG elements, lowercased.
    static let elements: Swift::Set<Swift::String> = [
        "a", "abbr", "address", "area", "article", "aside", "audio", "b", "base", "bdi", "bdo", "blockquote", "body",
        "br", "button", "canvas", "caption", "cite", "code", "col", "colgroup", "data", "datalist", "dd", "del",
        "details", "dfn", "dialog", "div", "dl", "dt", "em", "embed", "fieldset", "figcaption", "figure", "footer",
        "form", "h1", "h2", "h3", "h4", "h5", "h6", "head", "header", "hgroup", "hr", "html", "i", "iframe", "img",
        "input", "ins", "kbd", "label", "legend", "li", "link", "main", "map", "mark", "menu", "meta", "meter", "nav",
        "noscript", "object", "ol", "optgroup", "option", "output", "p", "picture", "pre", "progress", "q", "rp",
        "rt", "ruby", "s", "samp", "script", "search", "section", "select", "slot", "small", "source", "span",
        "strong", "style", "sub", "summary", "sup", "table", "tbody", "td", "template", "textarea", "tfoot", "th",
        "thead", "time", "title", "tr", "track", "u", "ul", "var", "video", "wbr",
        "svg", "circle", "clippath", "defs", "ellipse", "g", "image", "line", "lineargradient", "marker", "mask",
        "path", "pattern", "polygon", "polyline", "radialgradient", "rect", "stop", "symbol", "text", "textpath",
        "tspan", "use",
    ]

    /// Whether `text` holds CSS: an `@media` block, or a selector followed by `{` and `property:`.
    static func css(_ text: Swift::String) -> Swift::Bool {
        if text.contains("@media") { return true }
        let characters = Swift::Array(text)
        for (index, character) in characters.enumerated() where character == "{" {
            let before = characters[..<index].reversed().drop { $0 == " " }
            guard let last = before.first, last.isLetter || last.isNumber || last == ")" || last == "]" || last == "*"
            else { continue }
            var cursor = index + 1
            while cursor < characters.count, characters[cursor].isWhitespace { cursor += 1 }
            let property = cursor
            while cursor < characters.count, characters[cursor].isLowercase || characters[cursor] == "-" { cursor += 1 }
            guard cursor > property else { continue }
            while cursor < characters.count, characters[cursor] == " " { cursor += 1 }
            if cursor < characters.count, characters[cursor] == ":" { return true }
        }
        return false
    }
}
