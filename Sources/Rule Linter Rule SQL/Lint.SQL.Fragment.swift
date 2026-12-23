#if Command
    package import Lint
    package import Lint_Place
    internal import Lint_Rule_Scope
    package import SwiftSyntax

    extension Lint.SQL {

        package enum Fragment {}
    }

    extension Lint.SQL.Fragment {

        package static func sites(in source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
            Visitor.sites(in: source.tree).compactMap { site in
                guard let problem = problem(of: site.literal) else { return nil }
                return Lint.Rule.Site(site.macro, case: name(of: problem))
            }
        }

        package static func problem(of literal: StringLiteralExprSyntax) -> Problem? {
            if Lint.SQL.Statement.leads(Lint.SQL.Statement.text(of: literal)) { return .statement }
            if quotes(literal) { return .quoted }
            if !literal.segments.contains(where: { $0.is(ExpressionSegmentSyntax.self) }) { return .literal }
            return nil
        }

        static func name(of problem: Problem) -> Swift::String {
            switch problem {
            case .statement: "statement"
            case .quoted: "quoted"
            case .literal: "literal"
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
#endif
