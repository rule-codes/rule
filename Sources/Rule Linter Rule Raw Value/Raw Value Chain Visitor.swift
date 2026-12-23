#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `chained rawvalue access` = Lint.Rule(.`chained rawvalue access`, suppression: .next) { source in
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            let index = source.index
            return Lint.Syntax.collect(MemberAccessExprSyntax.self, in: source.tree).compactMap { node -> Lint.Rule.Site? in
                guard let base = node.base else { return nil }
                let unwrapped = `Raw Value Chain Visitor`.peelParens(base)
                guard let baseAccess = unwrapped.as(MemberAccessExprSyntax.self),
                    baseAccess.declName.baseName.text == "rawValue"
                else { return nil }
                if let receiver = baseAccess.base,
                    rawValueReceiverIsRawValuedEnum(receiver, at: Syntax(node), index: index)
                {
                    return nil
                }
                return Lint.Rule.Site(node.declName.baseName)
            }
        }
    }

    internal enum `Raw Value Chain Visitor` {
    }

    extension `Raw Value Chain Visitor` {
        static func peelParens(_ expr: ExprSyntax) -> ExprSyntax {
            var current = expr
            while true {
                if let tuple = current.as(TupleExprSyntax.self),
                    tuple.elements.count == 1,
                    let only = tuple.elements.first?.expression,
                    tuple.elements.first?.label == nil
                {
                    current = only
                    continue
                }
                if let optionalChain = current.as(OptionalChainingExprSyntax.self) {
                    current = optionalChain.expression
                    continue
                }
                if let forceUnwrap = current.as(ForceUnwrapExprSyntax.self) {
                    current = forceUnwrap.expression
                    continue
                }
                break
            }
            return current
        }
    }
#endif
