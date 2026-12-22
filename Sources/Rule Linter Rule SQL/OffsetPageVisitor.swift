public import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `offset page` = Lint.Rule(
        id: "offset page",
        default: .warning,
        controls: [
            .init(
                id: "offset page after a limit",
                source: """
                    let page = Item.order { $0.id }.limit(size).offset(skip)
                    """,
                path: "Sources/Controls SQL/Page.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "offset page after a row",
                source: """
                    let page = Item.where { $0.id > last }.order { $0.id }.limit(size + 1)
                    """,
                path: "Sources/Controls SQL/After.swift",
                expectation: .clean
            ),
            .init(
                id: "offset page of one row",
                source: """
                    let third = Item.order { $0.id }.limit(1).offset(place)
                    """,
                path: "Sources/Controls SQL/Third.swift",
                expectation: .clean
            ),
            .init(
                id: "offset page in a view",
                source: """
                    let moved = Text(title).lineLimit(2).offset(drag)
                    """,
                path: "Sources/Controls SwiftUI/Moved.swift",
                expectation: .clean
            ),
            .init(
                id: "offset page in a test file",
                source: """
                    let page = Item.order { $0.id }.limit(size).offset(skip)
                    """,
                path: "Tests/Controls Store Tests/Page Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard !Lint.Scope.Target.isTest(source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let findings = OffsetPageVisitor.names(in: source.tree).map { name in
                Lint.Scope.record(
                    at: name,
                    in: source,
                    severity: severity,
                    identifier: "offset page",
                    message: `offset page message`
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

package let `offset page message`: Swift::String =
    "[offset page]: checks every `.offset(…)` outside `Tests/` that takes a value which is no literal, in a chain with a "
    + "`.limit(…)` other than 1; it has no exemption list. The database reads and drops every row before the page, so each "
    + "page costs more than the one before it, and a row that arrives in between is shown twice or not at all. Fix: start "
    + "after the last row of the page before, in the same order: `Record.all.after(last).order { ($0.at, $0.id) }"
    + ".limit(limit + 1)`, where the extra row says that more follow."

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
