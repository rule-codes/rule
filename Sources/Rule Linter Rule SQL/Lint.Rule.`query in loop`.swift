public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `query in loop` = Lint.Rule(
        id: "query in loop",
        default: .warning,
        controls: [
            .init(
                id: "query in loop for body",
                source: """
                    func runs(_ db: borrowing SQLite.Connection, _ sweeps: [Sweep]) throws -> [[Result]] {
                      var all: [[Result]] = []
                      for sweep in sweeps { all.append(try Result.where { $0.sweep.eq(sweep.id) }.fetch.all(db)) }
                      return all
                    }
                    """,
                path: "Sources/Controls Store/Runs.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "query in loop map closure",
                source: """
                    func heads(_ db: borrowing SQLite.Connection, _ names: [String]) throws -> [Head?] {
                      try names.map { name in try Head.where { $0.name.eq(name) }.fetch.one(db) }
                    }
                    """,
                path: "Sources/Controls Store/Heads.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "query in loop sequence of a for",
                source: """
                    func show(_ db: borrowing SQLite.Connection) throws {
                      for item in try Item.limit(10).fetch.all(db) { print(item) }
                    }
                    """,
                path: "Sources/Controls Store/Print.swift",
                expectation: .clean
            ),
            .init(
                id: "query in loop batch",
                source: """
                    func save(_ db: borrowing SQLite.Connection, _ items: [Item]) throws {
                      try SQL.Batch.forEach(items) { chunk in try Item.insert { chunk }.execute(db) }
                    }
                    """,
                path: "Sources/Controls Store/Save.swift",
                expectation: .clean
            ),
            .init(
                id: "query in loop migration",
                source: """
                    func migrate(_ db: borrowing SQLite.Connection) throws {
                      for statement in statements { try db.execute(statement) }
                    }
                    """,
                path: "Sources/Controls Store/Controls.Migration.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "query in loop in a test file",
                source: """
                    for id in ids { _ = try Item.where { $0.id.eq(id) }.fetch.one(db) }
                    """,
                path: "Tests/Controls Store Tests/Items Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "query in loop through a helper",
                source: """
                    func run(_ db: borrowing SQLite.Connection, _ sweep: Sweep) throws -> [Result] {
                      try Result.where { $0.sweep.eq(sweep.id) }.fetch.all(db, maximum: 100)
                    }
                    func runs(_ db: borrowing SQLite.Connection, _ sweeps: [Sweep]) throws -> [[Result]] {
                      var all: [[Result]] = []
                      for sweep in sweeps { all.append(try run(db, sweep)) }
                      return all
                    }
                    """,
                path: "Sources/Controls Store/Runs.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "query in loop helper outside a loop",
                source: """
                    func run(_ db: borrowing SQLite.Connection, _ sweep: Sweep) throws -> [Result] {
                      try Result.where { $0.sweep.eq(sweep.id) }.fetch.all(db, maximum: 100)
                    }
                    func latest(_ db: borrowing SQLite.Connection, _ sweep: Sweep) throws -> [Result] {
                      try run(db, sweep)
                    }
                    """,
                path: "Sources/Controls Store/Latest.swift",
                expectation: .clean
            ),
            .init(
                id: "query in loop helper without a statement",
                source: """
                    func label(_ sweep: Sweep) -> String { sweep.name }
                    func labels(_ sweeps: [Sweep]) -> [String] {
                      var all: [String] = []
                      for sweep in sweeps { all.append(label(sweep)) }
                      return all
                    }
                    """,
                path: "Sources/Controls Store/Labels.swift",
                expectation: .clean
            ),
            .init(
                id: "query in loop list of statements",
                source: """
                    func install(_ db: borrowing SQLite.Connection) throws {
                      for statement in Schema.statements { _ = try db.execute(statement.query) }
                    }
                    """,
                path: "Sources/Controls Store/Schema.swift",
                expectation: .clean
            ),
            .init(
                id: "query in loop over batches",
                source: """
                    func keep(_ db: borrowing SQLite.Connection, _ records: [Item]) throws {
                      for batch in Store.batches(records) { try Item.keeping(batch).execute(db) }
                    }
                    """,
                path: "Sources/Controls Store/Keep.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            let path = source.path
            guard !Lint.Scope.Target.isTest(path), !path.underlying.contains("Migration"),
                !(Lint.Scope.Target.name(of: path)?.hasSuffix("Test Support") ?? false)
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let visitor = QueryInLoopVisitor(module: Lint.SQL.Module.of(source))
            visitor.walk(source.tree)
            let findings = visitor.queries.map { query in
                Lint.Scope.record(
                    at: query,
                    in: source,
                    severity: severity,
                    identifier: "query in loop",
                    message: `query in loop message`
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

package let `query in loop message`: Swift::String =
    "[query in loop]: a statement is sent to the database once for each pass of a loop: in the body of a `for`, "
    + "`while` or `repeat`, or in the closure of a `map`, `compactMap`, `flatMap` or `forEach`. The number of "
    + "statements grows with the rows the loop runs over. A call to a function of the same module that sends a "
    + "statement itself is read too. Fix: one statement for all of them: a `where … in`, a "
    + "join, a `group`, or `newest(per:by:)`. Batches, migrations and a loop that executes each statement of a "
    + "list are not read."

internal final class QueryInLoopVisitor: SyntaxVisitor {
    var queries: [Syntax] = []
    private var seen: Swift::Set<AbsolutePosition> = []
    let module: Lint.SQL.Module

    static let iterating: Swift::Set<Swift::String> = ["map", "compactMap", "flatMap", "forEach"]

    init(module: Lint.SQL.Module = Lint.SQL.Module()) {
        self.module = module
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
        guard !Self.batched(node.sequence), !Self.fixed(node.sequence) else {
            return .visitChildren
        }
        find(in: Syntax(node.body), listed: Self.names(in: Syntax(node.pattern)))
        return .visitChildren
    }

    static func names(in pattern: Syntax) -> Swift::Set<Swift::String> {
        Swift::Set(
            pattern.tokens(viewMode: .sourceAccurate).compactMap { token in
                if case .identifier(let name) = token.tokenKind { return name }
                return nil
            }
        )
    }

    override func visit(_ node: WhileStmtSyntax) -> SyntaxVisitorContinueKind {
        find(in: Syntax(node.body))
        return .visitChildren
    }

    override func visit(_ node: RepeatStmtSyntax) -> SyntaxVisitorContinueKind {
        find(in: Syntax(node.body))
        return .visitChildren
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            Self.iterating.contains(member.declName.baseName.text),
            member.base?.trimmedDescription.hasSuffix("Batch") != true,
            !Self.defaulted(node),
            !(member.base.map(Self.fixed) ?? false)
        else { return .visitChildren }
        for argument in node.arguments {
            if let closure = argument.expression.as(ClosureExprSyntax.self) { find(in: Syntax(closure)) }
        }
        if let closure = node.trailingClosure { find(in: Syntax(closure)) }
        return .visitChildren
    }

    static func batched(_ sequence: ExprSyntax) -> Bool {
        guard let call = sequence.as(FunctionCallExprSyntax.self) else { return false }
        let name =
            call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
            ?? call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text ?? ""
        return name.lowercased().contains("batch")
    }

    static func fixed(_ sequence: ExprSyntax) -> Bool {
        if sequence.is(ArrayExprSyntax.self) { return true }
        guard let member = sequence.as(MemberAccessExprSyntax.self) else { return false }
        if member.declName.baseName.text == "lazy", let base = member.base { return fixed(base) }
        return member.declName.baseName.text == "allCases"
    }

    static func defaulted(_ call: FunctionCallExprSyntax) -> Bool {
        var current = Syntax(call)
        while let parent = current.parent, parent.is(TryExprSyntax.self) || parent.is(AwaitExprSyntax.self) {
            current = parent
        }
        guard let list = current.parent?.as(ExprListSyntax.self),
            let index = list.firstIndex(where: { Syntax($0) == current })
        else { return false }
        let next = list.index(after: index)
        guard next != list.endIndex else { return false }
        return list[next].as(BinaryOperatorExprSyntax.self)?.operator.text == "??"
    }

    private func find(in body: Syntax, listed: Swift::Set<Swift::String> = []) {
        let finder = QueryFinder(listed: listed, module: module)
        finder.walk(body)
        for query in finder.queries where seen.insert(query.positionAfterSkippingLeadingTrivia).inserted {
            queries.append(query)
        }
    }
}

private final class QueryFinder: SyntaxVisitor {
    var queries: [Syntax] = []
    let listed: Swift::Set<Swift::String>
    let module: Lint.SQL.Module

    init(listed: Swift::Set<Swift::String>, module: Lint.SQL.Module) {
        self.listed = listed
        self.module = module
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if Lint.SQL.Read.isQuery(node), let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            !runsListed(node, member)
        {
            queries.append(Syntax(member.declName.baseName))
        } else if let helper = module.helper(node), helper.queries, !(helper.executesOnly && passesListed(node)) {
            if let member = node.calledExpression.as(MemberAccessExprSyntax.self) {
                queries.append(Syntax(member.declName.baseName))
            } else if let reference = node.calledExpression.as(DeclReferenceExprSyntax.self) {
                queries.append(Syntax(reference.baseName))
            }
        }
        return .visitChildren
    }

    private func passesListed(_ node: FunctionCallExprSyntax) -> Bool {
        guard !listed.isEmpty else { return false }
        return node.arguments.contains { listed.contains(Self.root(of: $0.expression)) }
    }

    private func runsListed(_ node: FunctionCallExprSyntax, _ member: MemberAccessExprSyntax) -> Bool {
        guard member.declName.baseName.text == "execute", !listed.isEmpty else { return false }
        if let reference = member.base?.as(DeclReferenceExprSyntax.self), listed.contains(reference.baseName.text) {
            return true
        }
        guard let statement = node.arguments.first?.expression else { return false }
        return listed.contains(Self.root(of: ExprSyntax(statement)))
    }

    private static func root(of expression: ExprSyntax) -> Swift::String {
        var current = expression
        while true {
            if let access = current.as(MemberAccessExprSyntax.self), let base = access.base {
                current = base
                continue
            }
            if let call = current.as(FunctionCallExprSyntax.self) {
                current = call.calledExpression
                continue
            }
            if let reference = current.as(DeclReferenceExprSyntax.self) { return reference.baseName.text }
            return ""
        }
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
}
