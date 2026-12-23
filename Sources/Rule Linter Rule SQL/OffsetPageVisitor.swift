#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `offset page` = Lint.Rule(.`offset page`) { source in
            OffsetPageVisitor.names(in: source.tree).map { Site($0) }
        }
    }

    internal enum OffsetPageVisitor {}

    extension OffsetPageVisitor {
        static func names(in tree: SourceFileSyntax) -> [TokenSyntax] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).compactMap { node in
                guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                    member.declName.baseName.text == "offset",
                    node.arguments.count == 1, let argument = node.arguments.first, argument.label == nil,
                    !argument.expression.is(IntegerLiteralExprSyntax.self),
                    let limit = limit(before: member.base) ?? limit(after: node),
                    limit.as(IntegerLiteralExprSyntax.self)?.literal.text != "1"
                else { return nil }
                return member.declName.baseName
            }
        }

        private static func limit(before expression: ExprSyntax?) -> ExprSyntax? {
            var current = expression
            while let node = current {
                if let call = node.as(FunctionCallExprSyntax.self) {
                    if let limit = limit(of: call) { return limit }
                    current = call.calledExpression
                } else {
                    current = node.as(MemberAccessExprSyntax.self)?.base
                }
            }
            return nil
        }

        private static func limit(after node: FunctionCallExprSyntax) -> ExprSyntax? {
            var current = Syntax(node)
            while let parent = current.parent {
                if let member = parent.as(MemberAccessExprSyntax.self), member.base.map(Syntax.init) == current {
                    current = parent
                } else if let call = parent.as(FunctionCallExprSyntax.self), Syntax(call.calledExpression) == current {
                    if let limit = limit(of: call) { return limit }
                    current = parent
                } else {
                    return nil
                }
            }
            return nil
        }

        private static func limit(of call: FunctionCallExprSyntax) -> ExprSyntax? {
            guard let member = call.calledExpression.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "limit",
                let argument = call.arguments.first, argument.label == nil
            else { return nil }
            return argument.expression
        }
    }
#endif
