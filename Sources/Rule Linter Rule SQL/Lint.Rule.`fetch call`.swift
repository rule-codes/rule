public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `fetch call` = Lint.Rule(
        id: "fetch call",
        default: .warning,
        controls: [
            .init(
                id: "fetch call on a connection",
                source: """
                    func ids(_ connection: borrowing SQLite.Connection) throws -> [SQLite.Row] {
                      try connection.fetchAll(statement.query) { row in SQLite.Row(row) }
                    }
                    """,
                path: "Sources/Controls Store/Ids.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "fetch call on a type",
                source: """
                    func count(_ db: borrowing SQLite.Connection) throws -> Int? {
                      try Int.fetchOne(db, Item.count())
                    }
                    """,
                path: "Sources/Controls Store/Count.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "fetch call through the view",
                source: """
                    func items(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      try Item.order(by: \\.id).fetch.all(db)
                    }
                    """,
                path: "Sources/Controls Store/Items.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            guard !Lint.Scope.Target.isTest(source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let visitor = FetchCallVisitor()
            visitor.walk(source.tree)
            let findings = visitor.names.map { name in
                Lint.Scope.record(
                    at: name,
                    in: source,
                    severity: severity,
                    identifier: "fetch call",
                    message: `fetch call message`
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

package let `fetch call message`: Swift::String =
    "[fetch call]: checks every call of a member named `fetchAll`, `fetchOne` or `fetchCount` outside `Tests/`; "
    + "it has no exemption list. Those are the call-level interface's own functions on a connection and the "
    + "helpers over them: a driver's plumbing with a compound name. Fix: run the typed statement through its "
    + "fetch view, `statement.fetch.all(connection)`, `.fetch.one(connection)` or `.fetch.count(connection)`; "
    + "a hand-written `#sql` gets a result type, `#sql(\"…\", as: Row.self)`, and is fetched the same way."

internal final class FetchCallVisitor: SyntaxVisitor {
    var names: [TokenSyntax] = []

    init() {
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            ["fetchAll", "fetchOne", "fetchCount"].contains(member.declName.baseName.text)
        {
            names.append(member.declName.baseName)
        }
        return .visitChildren
    }
}
