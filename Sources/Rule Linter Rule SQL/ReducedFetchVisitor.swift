public import Lint
internal import Lint_Rule_Scope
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
            let findings = ReducedFetchVisitor(module: Lint.SQL.Module.of(source), in: source.tree).reducers.map { reducer in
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
    + "select of the columns used. Rows grouped by a key path and read only as `groups[parent.id]` put children "
    + "under their parents and are no finding."

internal struct ReducedFetchVisitor {
    var reducers: [Syntax] = []
    private var seen: Swift::Set<AbsolutePosition> = []
    let module: Lint.SQL.Module
    let returning: Swift::Bool

    init(module: Lint.SQL.Module = Lint.SQL.Module(), returning: Swift::Bool = false, in tree: some SyntaxProtocol) {
        self.module = module
        self.returning = returning
        for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
            visit(node)
        }
    }
}

extension ReducedFetchVisitor {

    private mutating func visit(_ node: FunctionCallExprSyntax) {
        if returning {
            guard Lint.SQL.Read.isReturningFetchAll(node) else { return }
        } else {
            guard Lint.SQL.Read.isFetchAll(node) || module.helper(node)?.returnsRows == true else { return }
        }
        var (top, reducer) = Lint.SQL.Read.carried(ExprSyntax(node), shaping: returning)
        while returning, reducer == nil, let call = Self.wrapper(of: top) {
            (top, reducer) = Lint.SQL.Read.carried(ExprSyntax(call), shaping: true)
        }
        if let reducer {
            note(Syntax(reducer))
        } else if let filter = Lint.SQL.Read.loopFilter(over: top) {
            note(Syntax(filter.whereKeyword))
        } else if returning, let grouping = Self.grouping(top) {
            if let body = Lint.SQL.Read.body(around: top), Self.nests(grouping, in: body) { return }
            note(top)
        } else if let name = Lint.SQL.Read.bound(top), let body = Lint.SQL.Read.body(around: top) {
            uses(of: name, in: body, after: top.endPosition)
        }
    }

    private mutating func uses(of name: Swift::String, in body: Syntax, after position: AbsolutePosition) {
        var reductions: [Syntax] = []
        var whole = false
        for reference in ReferenceFinder.references(named: name, after: position, in: body) {
            let (top, reducer) = Lint.SQL.Read.carried(ExprSyntax(reference), shaping: returning)
            if let reducer {
                reductions.append(Syntax(reducer))
            } else if let filter = Lint.SQL.Read.loopFilter(over: top) {
                reductions.append(Syntax(filter.whereKeyword))
            } else if let grouping = Self.grouping(top), !Self.nests(grouping, in: body) {
                reductions.append(top)
            } else {
                whole = true
                if returning, let next = Lint.SQL.Read.bound(top) { uses(of: next, in: body, after: top.endPosition) }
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

    private mutating func note(_ node: Syntax) {
        guard seen.insert(node.positionAfterSkippingLeadingTrivia).inserted else { return }
        reducers.append(node)
    }

    private static func wrapper(of expression: Syntax) -> FunctionCallExprSyntax? {
        guard let item = expression.parent?.as(CodeBlockItemSyntax.self), let list = item.parent?.as(CodeBlockItemListSyntax.self),
            list.count == 1, let closure = list.parent?.as(ClosureExprSyntax.self)
        else { return nil }
        if let call = closure.parent?.as(FunctionCallExprSyntax.self), call.trailingClosure?.id == closure.id {
            return call
        }
        return nil
    }

    private static func grouping(_ expression: Syntax) -> FunctionCallExprSyntax? {
        guard let argument = expression.parent?.as(LabeledExprSyntax.self), argument.label?.text == "grouping",
            let call = argument.parent?.parent?.as(FunctionCallExprSyntax.self),
            Lint.SQL.Read.isDictionary(call.calledExpression)
        else { return nil }
        return call
    }

    private static func nests(_ grouping: FunctionCallExprSyntax, in body: Syntax) -> Swift::Bool {
        guard grouping.arguments.last?.label?.text == "by", grouping.arguments.last?.expression.is(KeyPathExprSyntax.self) == true,
            grouping.trailingClosure == nil, let name = Lint.SQL.Read.bound(Syntax(grouping))
        else { return false }
        let references = ReferenceFinder.references(named: name, after: grouping.endPosition, in: body)
        return !references.isEmpty
            && references.allSatisfy { reference in
                guard let lookup = reference.parent?.as(SubscriptCallExprSyntax.self), lookup.calledExpression.id == ExprSyntax(reference).id,
                    let key = lookup.arguments.first, key.label == nil
                else { return false }
                return key.expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "id"
            }
    }
}
