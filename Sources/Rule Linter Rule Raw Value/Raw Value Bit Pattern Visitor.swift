#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `bitpattern rawvalue chain` = Lint.Rule(.`bitpattern rawvalue chain`, suppression: .next) { source in
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            return Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree).flatMap { node in
                node.arguments.compactMap { arg -> Lint.Rule.Site? in
                    guard let label = arg.label, label.text == "bitPattern",
                        `Raw Value Bit Pattern Visitor`.containsRawValueAccess(arg.expression)
                    else { return nil }
                    return Lint.Rule.Site(label)
                }
            }
        }
    }

    internal enum `Raw Value Bit Pattern Visitor` {
    }

    extension `Raw Value Bit Pattern Visitor` {
        static func containsRawValueAccess(_ expr: ExprSyntax) -> Swift::Bool {
            var current = expr
            while let tuple = current.as(TupleExprSyntax.self), tuple.elements.count == 1,
                let only = tuple.elements.first, only.label == nil
            {
                current = only.expression
            }
            guard let member = current.as(MemberAccessExprSyntax.self) else { return false }
            return member.declName.baseName.text == "rawValue"
        }
    }
#endif
