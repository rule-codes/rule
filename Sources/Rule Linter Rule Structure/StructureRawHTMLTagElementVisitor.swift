#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `raw html tag element` = Lint.Rule(.`raw html tag element`) { source in
            StructureRawHTMLTagElementVisitor.matches(in: source.tree)
        }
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

    internal enum StructureRawHTMLTagElementVisitor {}

    extension StructureRawHTMLTagElementVisitor {

        static func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).compactMap(match)
        }

        private static func match(_ node: FunctionCallExprSyntax) -> Lint.Rule.Site? {
            guard Self.isRawHTMLTagElementCall(node.calledExpression) else {
                return nil
            }
            guard
                let first = node.arguments.first,
                first.label?.text == "tag",
                let literal = first.expression.as(StringLiteralExprSyntax.self),
                literal.segments.count == 1,
                let segment = literal.segments.first?.as(StringSegmentSyntax.self)
            else {
                return nil
            }
            let tag = segment.content.text
            guard structureRawHTMLTagElementTypedTags.contains(tag) else {
                return nil
            }
            return Lint.Rule.Site(node, case: "typed element", ["tag": tag])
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
#endif
