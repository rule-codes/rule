public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `unbounded fetch` = Lint.Rule(
        id: "unbounded fetch",
        default: .warning,
        controls: [
            .init(
                id: "unbounded fetch without a limit",
                source: """
                    func items(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      try Item.order(by: \\.id).fetch.all(db)
                    }
                    """,
                path: "Sources/Controls Store/Items.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unbounded fetch after a limit",
                source: """
                    func items(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      try Item.order(by: \\.id).limit(50).fetch.all(db)
                    }
                    """,
                path: "Sources/Controls Store/Page.swift",
                expectation: .clean
            ),
            .init(
                id: "unbounded fetch with a stated maximum",
                source: """
                    func kinds(_ db: borrowing SQLite.Connection) throws -> [Kind] {
                      try Kind.order(by: \\.id).fetch.all(db, maximum: 16)
                    }
                    """,
                path: "Sources/Controls Store/Kinds.swift",
                expectation: .clean
            ),
            .init(
                id: "unbounded fetch in a test file",
                source: """
                    let items = try Item.fetch.all(db)
                    """,
                path: "Tests/Controls Store Tests/Items Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard !Lint.Scope.Target.isTest(source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let visitor = UnboundedFetchVisitor()
            visitor.walk(source.tree)
            let findings = visitor.names.map { name in
                Lint.Scope.record(
                    at: name,
                    in: source,
                    severity: severity,
                    identifier: "unbounded fetch",
                    message: `unbounded fetch message`
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

package let `unbounded fetch message`: Swift::String =
    "[unbounded fetch]: checks every `fetch.all` outside `Tests/` whose receiver holds no `.limit(` in its chain and that states "
    + "no `maximum:`; "
    + "it has no exemption list. Such a read loads every matching row into memory, and the number of rows can "
    + "grow without end. Fix: bound the statement in the same chain, `statement.limit(n).fetch.all(connection)`; "
    + "state the bound of a read that is small by nature, `fetch.all(connection, maximum: n)`, which throws when "
    + "the database returns more; or page through it."

internal final class UnboundedFetchVisitor: SyntaxVisitor {
    var names: [TokenSyntax] = []

    init() {
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if let all = node.calledExpression.as(MemberAccessExprSyntax.self),
            all.declName.baseName.text == "all",
            let fetch = all.base?.as(MemberAccessExprSyntax.self),
            fetch.declName.baseName.text == "fetch",
            !Self.limited(fetch.base),
            !Lint.SQL.Read.writes(fetch.base),
            !node.arguments.contains(where: { $0.label?.text == "maximum" })
        {
            names.append(all.declName.baseName)
        }
        return .visitChildren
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
