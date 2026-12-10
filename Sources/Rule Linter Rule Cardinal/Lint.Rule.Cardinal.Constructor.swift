public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `zero or one literal` = Lint.Rule(
        id: "zero or one literal",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "zero or one literal cardinal zero",
                source: "let value = Cardinal(0)",
                path: "Sources/Cardinal Consumer/CardinalZero.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "zero or one literal cardinal two",
                source: "let value = Cardinal(2)",
                path: "Sources/Cardinal Consumer/CardinalTwo.swift",
                expectation: .clean
            ),
            .init(
                id: "zero or one literal other type",
                source: "let value = Ordinal(1)",
                path: "Sources/Cardinal Consumer/OrdinalOne.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if Lint.Brand.owned(["Cardinal"], in: source) { return [] }
            return source.records(
                for: FunctionCallExprSyntax.self,
                where: {
                    CardinalConstructorVisitor.accessor(of: $0) != nil
                        && $0.calledExpression.firstToken(viewMode: .sourceAccurate) != nil
                },
                severity: severity,
                identifier: "zero or one literal",
                message: cardinalZeroOneConstructorMessage
            )
        },
        repair: { source in
            if Lint.Brand.owned(["Cardinal"], in: source) { return .unchanged }
            let rewriter = CardinalConstructorRewriter(viewMode: .sourceAccurate)
            let rewritten = rewriter.visit(source.tree)
            guard rewriter.changed else { return .unchanged }
            return .edits([.rewrite(path: source.path, contents: rewritten.description)])
        }
    )
}

/// Each `Cardinal(0)` and `Cardinal(1)` as `Cardinal.zero` and `Cardinal.one`, the type spelled as the call spelled it:
/// the type stays written, so what the expression's type is inferred to be does not change.
internal final class CardinalConstructorRewriter: SyntaxRewriter {
    var changed: Swift::Bool = false

    override func visit(_ node: FunctionCallExprSyntax) -> ExprSyntax {
        let visited = super.visit(node)
        guard let call = visited.as(FunctionCallExprSyntax.self),
            let accessor = CardinalConstructorVisitor.accessor(of: call)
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

@usableFromInline
internal let cardinalZeroOneConstructorMessage: Swift::String =
    "[zero or one literal] [INFRA-101]: `Cardinal(0)` / `Cardinal(1)` "
    + "constructor calls with literal `0` or `1` bypass the typed-system literal "
    + "discipline. Use the canonical accessors `.zero` / `.one` instead. If this site "
    + "is the typed-system bottom-out, escalate to supervisor and apply "
    + "`// swift-linter:disable:next zero or one literal` with a "
    + "`// REASON: <citation>` continuation."
