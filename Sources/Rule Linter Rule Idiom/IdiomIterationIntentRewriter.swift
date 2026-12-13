internal import Lint
internal import SwiftSyntax

internal final class IdiomIterationIntentRewriter: SyntaxRewriter {
    var changed: Swift::Bool = false

    override func visit(_ node: ForStmtSyntax) -> StmtSyntax {
        let visited = super.visit(node)
        guard let loop = visited.as(ForStmtSyntax.self),
            let counted = idiomCountedLoop(loop),
            idiomCounterOnlySubscripts(loop, collection: counted.collection)
        else { return visited }
        var sequence = ExprSyntax(
            MemberAccessExprSyntax(base: counted.collection.trimmed, name: .identifier("indices"))
        )
        if counted.reversed {
            sequence = ExprSyntax(
                FunctionCallExprSyntax(
                    calledExpression: ExprSyntax(MemberAccessExprSyntax(base: sequence, name: .identifier("reversed"))),
                    leftParen: .leftParenToken(),
                    arguments: LabeledExprListSyntax([]),
                    rightParen: .rightParenToken()
                )
            )
        }
        changed = true
        return StmtSyntax(
            loop.with(
                \.sequence,
                sequence.with(\.leadingTrivia, loop.sequence.leadingTrivia).with(\.trailingTrivia, loop.sequence.trailingTrivia)
            )
        )
    }
}
