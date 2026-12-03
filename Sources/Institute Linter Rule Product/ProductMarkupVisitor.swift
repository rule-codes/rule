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

    override func visit(_ node: StringLiteralExprSyntax) -> SyntaxVisitorContinueKind {
        let text = Self.plain(node)
        if Self.markup(text) {
            found.append((node.positionAfterSkippingLeadingTrivia, "markup in a string literal"))
        } else if Self.css(text) {
            found.append((node.positionAfterSkippingLeadingTrivia, "CSS in a string literal"))
        }
        return .skipChildren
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

    /// Whether `text` holds a tag: `<` followed by a lowercase tag name, or `</` and one, ending at a space, `>` or `/`.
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
            if characters[end] == ">" || characters[end] == " " || characters[end] == "/" { return true }
        }
        return false
    }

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
