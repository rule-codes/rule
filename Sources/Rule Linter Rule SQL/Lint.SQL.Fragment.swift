package import Lint
internal import Lint_Rule_Scope
package import SwiftSyntax

extension Lint.SQL {

    package enum Fragment {}
}

extension Lint.SQL.Fragment {

    package static func sites(in source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        Visitor.sites(in: source.tree).compactMap { site in
            guard let problem = problem(of: site.literal) else { return nil }
            let (found, fix) = message(problem)
            return Lint.Rule.Site(site.macro, found: found, fix: fix)
        }
    }

    package static func problem(of literal: StringLiteralExprSyntax) -> Problem? {
        if Lint.SQL.Statement.leads(Lint.SQL.Statement.text(of: literal)) { return .statement }
        if quotes(literal) { return .quoted }
        if !literal.segments.contains(where: { $0.is(ExpressionSegmentSyntax.self) }) { return .literal }
        return nil
    }

    static func message(_ problem: Problem) -> (found: Swift::String, fix: Swift::String) {
        switch problem {
        case .statement:
            (
                "This `#sql` is a whole statement.",
                "build it with `@Table` and `@Selection`, `With` for a common table expression, or move schema into "
                    + "the `… Schema` target."
            )

        case .quoted:
            (
                "This `#sql` names a table or column by a quoted identifier.",
                "interpolate the column (`\\(Table.columns.name)`) or the table (`\\(Table.self)`)."
            )

        case .literal:
            (
                "This `#sql` interpolates nothing, so it is text the builders could state.",
                "use the builders (`true`, a column, an operator) or interpolate the columns it reads."
            )
        }
    }

    static func quotes(_ literal: StringLiteralExprSyntax) -> Swift::Bool {
        for segment in literal.segments {
            guard let plain = segment.as(StringSegmentSyntax.self) else { continue }
            let text = plain.content.text
            let raw = literal.openingPounds != nil || literal.openingQuote.tokenKind == .multilineStringQuote
            if raw, text.contains("\"") { return true }
            if text.contains("\\\"") { return true }
        }
        return false
    }
}
