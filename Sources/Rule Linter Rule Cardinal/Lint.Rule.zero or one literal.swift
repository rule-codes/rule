#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `zero or one literal` = Lint.Rule(
            .`zero or one literal`,
            suppression: .next,
            repair: { source in
                if Lint.Brand.owned(["Cardinal"], in: source) { return .unchanged }
                let rewriter = CardinalConstructorRewriter(viewMode: .sourceAccurate)
                let rewritten = rewriter.visit(source.tree)
                guard rewriter.changed else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: rewritten.description)])
            }
        ) { source in
            if Lint.Brand.owned(["Cardinal"], in: source) { return [] }
            return Lint.Syntax.collect(
                FunctionCallExprSyntax.self,
                in: source.tree,
                where: {
                    `Cardinal Constructor Visitor`.accessor(of: $0) != nil
                        && $0.calledExpression.firstToken(viewMode: .sourceAccurate) != nil
                }
            ).map { Lint.Rule.Site($0) }
        }
    }

    internal final class CardinalConstructorRewriter: SyntaxRewriter {
        var changed: Swift::Bool = false

        override func visit(_ node: FunctionCallExprSyntax) -> ExprSyntax {
            let visited = super.visit(node)
            guard let call = visited.as(FunctionCallExprSyntax.self),
                let accessor = `Cardinal Constructor Visitor`.accessor(of: call)
            else { return visited }
            var type = call.calledExpression
            if let member = type.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "init",
                let base = member.base
            {
                type = base
            }
            changed = true
            return ExprSyntax(
                MemberAccessExprSyntax(base: type.trimmed, name: .identifier(accessor))
                    .with(\.leadingTrivia, call.leadingTrivia)
                    .with(\.trailingTrivia, call.trailingTrivia)
            )
        }
    }
#endif
