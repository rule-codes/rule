#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unbounded fetch` = Lint.Rule(.`unbounded fetch`) { source in
            UnboundedFetchVisitor.names(in: source.tree).map { Site($0) }
        }
    }

    internal enum UnboundedFetchVisitor {
    }

    extension UnboundedFetchVisitor {
        static func names(in tree: some SyntaxProtocol) -> [TokenSyntax] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).compactMap { node in
                guard let all = node.calledExpression.as(MemberAccessExprSyntax.self),
                    all.declName.baseName.text == "all",
                    let fetch = all.base?.as(MemberAccessExprSyntax.self),
                    fetch.declName.baseName.text == "fetch",
                    !limited(fetch.base),
                    !Lint.SQL.Read.writes(fetch.base),
                    !node.arguments.contains(where: { $0.label?.text == "maximum" })
                else { return nil }
                return all.declName.baseName
            }
        }

        static func limited(_ expression: ExprSyntax?) -> Swift::Bool {
            var current = expression
            while let node = current {
                if let call = node.as(FunctionCallExprSyntax.self) {
                    if let member = call.calledExpression.as(MemberAccessExprSyntax.self),
                        member.declName.baseName.text == "limit"
                    {
                        return true
                    }
                    current = call.calledExpression
                } else if let member = node.as(MemberAccessExprSyntax.self) {
                    current = member.base
                } else if let optional = node.as(OptionalChainingExprSyntax.self) {
                    current = optional.expression
                } else if let forced = node.as(ForceUnwrapExprSyntax.self) {
                    current = forced.expression
                } else if let tuple = node.as(TupleExprSyntax.self), tuple.elements.count == 1 {
                    current = tuple.elements.first?.expression
                } else {
                    return false
                }
            }
            return false
        }
    }
#endif
