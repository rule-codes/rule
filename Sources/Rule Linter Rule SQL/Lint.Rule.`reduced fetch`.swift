public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `reduced fetch` = Lint.Rule(
        id: "reduced fetch",
        default: .warning,
        controls: [
            .init(
                id: "reduced fetch filtered in the chain",
                source: """
                    func open(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      try Item.order(by: \\.id).limit(50).fetch.all(db).filter { $0.isOpen }
                    }
                    """,
                path: "Sources/Controls Store/Open.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "reduced fetch searched after a binding",
                source: """
                    func newest(_ db: borrowing SQLite.Connection) throws -> Item? {
                      let items = try Item.fetch.all(db)
                      return items.map(Item.init).max { $0.at < $1.at }
                    }
                    """,
                path: "Sources/Controls Store/Newest.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "reduced fetch in a for where",
                source: """
                    func open(_ db: borrowing SQLite.Connection) throws {
                      for item in try Item.fetch.all(db) where item.isOpen { print(item) }
                    }
                    """,
                path: "Sources/Controls Store/Loop.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "reduced fetch used whole",
                source: """
                    func items(_ db: borrowing SQLite.Connection) throws -> [Row] {
                      let items = try Item.where { $0.isOpen }.limit(50).fetch.all(db)
                      return items.map(Row.init)
                    }
                    """,
                path: "Sources/Controls Store/Items.swift",
                expectation: .clean
            ),
            .init(
                id: "reduced fetch through a helper",
                source: """
                    func all(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      try Item.fetch.all(db, maximum: 500)
                    }
                    func open(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      try all(db).filter { $0.isOpen }
                    }
                    """,
                path: "Sources/Controls Store/Open.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "reduced fetch through a helper and a binding",
                source: """
                    func all(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      return try Item.fetch.all(db, maximum: 500).map { $0 }
                    }
                    func newest(_ db: borrowing SQLite.Connection) throws -> Item? {
                      let items = try all(db)
                      return items.max { $0.at < $1.at }
                    }
                    """,
                path: "Sources/Controls Store/Newest.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "reduced fetch helper used whole",
                source: """
                    func all(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      try Item.fetch.all(db, maximum: 500)
                    }
                    func items(_ db: borrowing SQLite.Connection) throws -> [Row] {
                      try all(db).map(Row.init)
                    }
                    """,
                path: "Sources/Controls Store/Items.swift",
                expectation: .clean
            ),
            .init(
                id: "reduced fetch in a test file",
                source: """
                    let open = try Item.fetch.all(db).filter { $0.isOpen }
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
            let visitor = ReducedFetchVisitor(module: Lint.SQL.Module.of(source))
            visitor.walk(source.tree)
            let findings = visitor.reducers.map { reducer in
                Lint.Scope.record(
                    at: reducer,
                    in: source,
                    severity: severity,
                    identifier: "reduced fetch",
                    message: `reduced fetch message`
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

package let `reduced fetch message`: Swift::String =
    "[reduced fetch]: the rows of a `fetch.all` are filtered, sorted, grouped, counted, searched or cut in Swift: "
    + "in the same chain, in a `for … where`, or through the `let` they were read into; a call to a function of the "
    + "same module that returns the rows of a `fetch.all` counts as that `fetch.all`. The work and the memory "
    + "then grow with every stored row, and a limit on the read does not change that. Fix: ask the database for "
    + "the answer: a `where`, an `order` with a `limit`, `newest(per:by:)`, `fetch.count`, `fetch.one`, or a "
    + "select of the columns used."

internal final class ReducedFetchVisitor: SyntaxVisitor {
    var reducers: [Syntax] = []
    private var seen: Swift::Set<AbsolutePosition> = []
    let module: Lint.SQL.Module

    init(module: Lint.SQL.Module = Lint.SQL.Module()) {
        self.module = module
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard Lint.SQL.Read.isFetchAll(node) || module.helper(node)?.returnsRows == true else { return .visitChildren }
        let (top, reducer) = Lint.SQL.Read.carried(ExprSyntax(node))
        if let reducer {
            note(Syntax(reducer))
        } else if let filter = Lint.SQL.Read.loopFilter(over: top) {
            note(Syntax(filter.whereKeyword))
        } else if let name = Lint.SQL.Read.bound(top), let body = Lint.SQL.Read.body(around: top) {
            uses(of: name, in: body, after: top.endPosition)
        }
        return .visitChildren
    }

    private func uses(of name: Swift::String, in body: Syntax, after position: AbsolutePosition) {
        let finder = ReferenceFinder(name: name, after: position)
        finder.walk(body)
        var reductions: [Syntax] = []
        var whole = false
        for reference in finder.references {
            let (top, reducer) = Lint.SQL.Read.carried(ExprSyntax(reference))
            if let reducer {
                reductions.append(Syntax(reducer))
            } else if let filter = Lint.SQL.Read.loopFilter(over: top) {
                reductions.append(Syntax(filter.whereKeyword))
            } else if Self.grouped(top) {
                reductions.append(top)
            } else {
                whole = true
            }
        }
        for reduction in reductions where !(whole && Self.looks(reduction)) { note(reduction) }
    }

    private static func looks(_ reduction: Syntax) -> Swift::Bool {
        guard let token = reduction.as(TokenSyntax.self), ["count", "first", "last", "isEmpty"].contains(token.text),
            let member = token.parent?.parent?.as(MemberAccessExprSyntax.self)
        else { return false }
        return member.parent?.as(FunctionCallExprSyntax.self)?.calledExpression.as(MemberAccessExprSyntax.self) != member
    }

    private func note(_ node: Syntax) {
        guard seen.insert(node.positionAfterSkippingLeadingTrivia).inserted else { return }
        reducers.append(node)
    }

    private static func grouped(_ expression: Syntax) -> Swift::Bool {
        guard let argument = expression.parent?.as(LabeledExprSyntax.self), argument.label?.text == "grouping",
            let call = argument.parent?.parent?.as(FunctionCallExprSyntax.self)
        else { return false }
        return call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Dictionary"
    }
}
