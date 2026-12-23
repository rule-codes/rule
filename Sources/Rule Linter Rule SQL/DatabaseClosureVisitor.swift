#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `database closure type` = Lint.Rule(.`database closure type`) { source in
            DatabaseClosureVisitor.closures(in: source.tree).map { Site($0.leftBrace) }
        }
    }

    internal enum DatabaseClosureVisitor {}

    extension DatabaseClosureVisitor {
        static func closures(in tree: SourceFileSyntax) -> [ClosureExprSyntax] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).flatMap { node -> [ClosureExprSyntax] in
                guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                    Lint.SQL.Edge.edges.contains(member.declName.baseName.text)
                else { return [] }
                let arguments = node.arguments.compactMap { $0.expression.as(ClosureExprSyntax.self) }
                let trailing = [node.trailingClosure].compactMap { $0 } + node.additionalTrailingClosures.map(\.closure)
                return (arguments + trailing).filter(untyped)
            }
        }

        static func untyped(_ closure: ClosureExprSyntax) -> Bool {
            guard closure.signature?.returnClause == nil else { return false }
            let statements = closure.statements
            guard statements.count > 1 else { return false }
            return ReturnVisitor.found(in: statements)
        }
    }
#endif
