public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `fetched keys` = Lint.Rule(
        id: "fetched keys",
        default: .warning,
        controls: [
            .init(
                id: "fetched keys bound into the next statement",
                source: """
                    func pages(_ db: borrowing SQLite.Connection) throws -> [Page] {
                      let ids = try Document.mine.select { $0.id }.fetch.all(db)
                      return try Page.where { $0.document.in(ids) }.fetch.all(db)
                    }
                    """,
                path: "Sources/Controls Store/Pages.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "fetched keys taken from fetched rows",
                source: """
                    func details(_ db: borrowing SQLite.Connection) throws -> [Detail] {
                      let documents = try Document.mine.fetch.all(db)
                      let ids = Set(documents.map(\\.id))
                      return Detail.all(documents, try Page.among(ids).fetch.all(db))
                    }
                    """,
                path: "Sources/Controls Store/Details.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "fetched keys left as a query",
                source: """
                    func details(_ db: borrowing SQLite.Connection) throws -> [Detail] {
                      let documents = Document.mine
                      let pages = try Page.where { $0.document.in(documents.select { $0.id }) }.fetch.all(db)
                      return Detail.all(try documents.fetch.all(db), pages)
                    }
                    """,
                path: "Sources/Controls Store/Queries.swift",
                expectation: .clean
            ),
            .init(
                id: "fetched keys of a write",
                source: """
                    func take(_ db: borrowing SQLite.Connection) throws -> [Page] {
                      let ids = try Document.update { $0.lease = 1 }.returning { $0.id }.fetch.all(db)
                      return try Page.where { $0.document.in(ids) }.fetch.all(db)
                    }
                    """,
                path: "Sources/Controls Store/Take.swift",
                expectation: .clean
            ),
            .init(
                id: "fetched keys in a test file",
                source: """
                    let ids = try Document.fetch.all(db)
                    let pages = try Page.among(ids).fetch.all(db)
                    """,
                path: "Tests/Controls Store Tests/Pages Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard !Lint.Scope.Target.isTest(source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let visitor = FetchedKeysVisitor()
            visitor.walk(source.tree)
            let findings = visitor.uses.map { use in
                Lint.Scope.record(
                    at: use,
                    in: source,
                    severity: severity,
                    identifier: "fetched keys",
                    message: `fetched keys message`
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

package let `fetched keys message`: Swift::String =
    "[fetched keys]: rows that `fetch.all` read go back to the database as values of the next statement. They cross "
    + "twice, each is a bound value of its own, and an engine allows a limited number of those. Fix: keep the first "
    + "statement a query and give it to the second, `Page.where { $0.document.in(documents.select { $0.id }) }`, or join "
    + "the two. The rows a write returned are not read: that write has run."

internal final class FetchedKeysVisitor: SyntaxVisitor {
    var uses: [Syntax] = []
    private var seen: Swift::Set<AbsolutePosition> = []

    static let collecting: Swift::Set<Swift::String> = ["Set", "Array"]

    static let narrowing: Swift::Set<Swift::String> = ["sorted", "prefix", "suffix", "dropFirst", "dropLast"]

    static let adding: Swift::Set<Swift::String> = ["formUnion", "append", "insert"]

    init() {
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard Lint.SQL.Read.isFetchAll(node) else { return .visitChildren }
        follow(Self.collected(ExprSyntax(node)))
        return .visitChildren
    }

    private func follow(_ value: Syntax) {
        if Self.isBound(value) {
            guard seen.insert(value.positionAfterSkippingLeadingTrivia).inserted else { return }
            uses.append(value)
        } else if let name = Lint.SQL.Read.bound(value) ?? Self.kept(value), let body = Lint.SQL.Read.body(around: value) {
            let finder = ReferenceFinder(name: name, after: value.endPosition)
            finder.walk(body)
            for reference in finder.references { follow(Self.collected(ExprSyntax(reference))) }
        }
    }

    private static func collected(_ expression: ExprSyntax) -> Syntax {
        let (top, reducer) = Lint.SQL.Read.carried(expression)
        if let reducer, narrowing.contains(reducer.text),
            let member = reducer.parent?.parent?.as(MemberAccessExprSyntax.self),
            let call = member.parent?.as(FunctionCallExprSyntax.self), call.calledExpression.id == member.id
        {
            return collected(ExprSyntax(call))
        }
        if let argument = top.parent?.as(LabeledExprSyntax.self), argument.label == nil,
            let call = argument.parent?.parent?.as(FunctionCallExprSyntax.self),
            let name = call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text,
            collecting.contains(name)
        {
            return collected(ExprSyntax(call))
        }
        if let call = running(top) { return collected(ExprSyntax(call)) }
        return top
    }

    private static func running(_ value: Syntax) -> FunctionCallExprSyntax? {
        var statement = value
        if let returned = value.parent?.as(ReturnStmtSyntax.self) { statement = Syntax(returned) }
        guard let item = statement.parent?.as(CodeBlockItemSyntax.self),
            let list = item.parent?.as(CodeBlockItemListSyntax.self),
            let closure = list.parent?.as(ClosureExprSyntax.self),
            item.id == list.last?.id, list.count == 1 || statement.is(ReturnStmtSyntax.self)
        else { return nil }
        if let call = closure.parent?.as(FunctionCallExprSyntax.self), call.trailingClosure?.id == closure.id { return call }
        if let argument = closure.parent?.as(LabeledExprSyntax.self) { return argument.parent?.parent?.as(FunctionCallExprSyntax.self) }
        return nil
    }

    private static func kept(_ value: Syntax) -> Swift::String? {
        if let sequence = value.parent?.as(ExprListSyntax.self), let last = sequence.last, last.id == value.id,
            sequence.count == 3, let name = sequence.first?.as(DeclReferenceExprSyntax.self)?.baseName.text
        {
            let operation = sequence[sequence.index(after: sequence.startIndex)]
            if operation.is(AssignmentExprSyntax.self) { return name }
            if operation.as(BinaryOperatorExprSyntax.self)?.operator.text == "+=" { return name }
            return nil
        }
        if let infix = value.parent?.as(InfixOperatorExprSyntax.self), infix.rightOperand.id == value.id,
            let name = infix.leftOperand.as(DeclReferenceExprSyntax.self)?.baseName.text
        {
            if infix.operator.is(AssignmentExprSyntax.self) { return name }
            if infix.operator.as(BinaryOperatorExprSyntax.self)?.operator.text == "+=" { return name }
            return nil
        }
        guard let argument = value.parent?.as(LabeledExprSyntax.self),
            let call = argument.parent?.parent?.as(FunctionCallExprSyntax.self),
            let member = call.calledExpression.as(MemberAccessExprSyntax.self),
            adding.contains(member.declName.baseName.text)
        else { return nil }
        return member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text
    }

    private static func isBound(_ value: Syntax) -> Swift::Bool {
        guard let argument = value.parent?.as(LabeledExprSyntax.self),
            let call = argument.parent?.parent?.as(FunctionCallExprSyntax.self)
        else { return false }
        let name = call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
        if name == "in" || name == "notIn" || (name == "not" && argument.label?.text == "in") { return true }
        var current = Syntax(call)
        while let parent = current.parent {
            if let query = parent.as(FunctionCallExprSyntax.self), Lint.SQL.Read.isQuery(query) {
                return current == Syntax(query.calledExpression)
            }
            guard parent.is(MemberAccessExprSyntax.self) || parent.is(FunctionCallExprSyntax.self) else { return false }
            current = parent
        }
        return false
    }
}
