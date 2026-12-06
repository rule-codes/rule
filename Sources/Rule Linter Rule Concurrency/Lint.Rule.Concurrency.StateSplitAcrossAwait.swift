public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// Actor state read before an await is not written after it (rule-codes/issues#20). An actor is reentrant: every
    /// `await` lets another call run, so a method that reads a stored property, awaits, then writes it (or indexes
    /// with a value it copied from it) acts on a stale read. The walk is in source order and ignores branches, so a
    /// guard that re-checks is a false finding; a directive with a `// REASON:` covers it.
    public static let `state split across await` = Lint.Rule(
        id: "state split across await",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "state split across await stale write",
                source: "actor Counter { var count = 0\nfunc step() async { let n = count; await work(); count = n + 1 } }",
                path: "Sources/Concurrency Consumer/Counter.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "state split across await write before",
                source: "actor Counter { var count = 0\nfunc step() async { count += 1; await work() } }",
                path: "Sources/Concurrency Consumer/Counter.swift",
                expectation: .clean
            ),
            .init(
                id: "state split across await read after",
                source: "actor Counter { var count = 0\nfunc step() async { await work(); let n = count; count = n + 1 } }",
                path: "Sources/Concurrency Consumer/Counter.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = ConcurrencyStateSplitVisitor(index: source.index)
            visitor.walk(source.tree)
            return visitor.positions.sorted().map { position in
                concurrencyRecord(
                    position,
                    in: source,
                    severity: severity,
                    identifier: "state split across await",
                    message: concurrencyStateSplitMessage
                )
            }
        }
    )
}

internal let concurrencyStateSplitMessage: Swift::String =
    "[state split across await]: this acts on actor state read before an `await`; another call may have changed it "
    + "while this one was suspended. Do the read, check and write in one synchronous step, or read the state again "
    + "after the `await`."

/// Finds the functions that run on an actor: the methods of an actor of this file, and functions with an `isolated`
/// parameter.
internal final class ConcurrencyStateSplitVisitor: SyntaxVisitor {
    let index: Lint.Source.Index
    var positions: Swift::Set<AbsolutePosition> = []
    private var actors: [Swift::String: Swift::Set<Swift::String>] = [:]

    init(index: Lint.Source.Index) {
        self.index = index
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
        let collector = ConcurrencyActorCollector(viewMode: .sourceAccurate)
        collector.walk(node)
        actors = collector.actors
        return .visitChildren
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        guard let body = node.body else { return .visitChildren }
        let parameters = node.signature.parameterClause.parameters
        let names = Swift::Set(parameters.map { ($0.secondName ?? $0.firstName).text })
        if let isolated = parameters.first(where: Self.isIsolated) {
            let walker = ConcurrencyStateSplitWalker(properties: [], isolated: (isolated.secondName ?? isolated.firstName).text)
            walker.walk(body)
            positions.formUnion(walker.positions)
            return .visitChildren
        }
        let isStatic = node.modifiers.contains { [.keyword(.static), .keyword(.class), .keyword(.nonisolated)].contains($0.name.tokenKind) }
        guard !isStatic, let owner = Self.owner(of: Syntax(node)), let properties = actors[owner] else { return .visitChildren }
        let walker = ConcurrencyStateSplitWalker(properties: properties.subtracting(names), isolated: nil)
        walker.walk(body)
        positions.formUnion(walker.positions)
        return .visitChildren
    }

    private static func isIsolated(_ parameter: FunctionParameterSyntax) -> Swift::Bool {
        guard let attributed = parameter.type.as(AttributedTypeSyntax.self) else { return false }
        return attributed.specifiers.contains { $0.trimmedDescription == "isolated" }
    }

    /// The name of the type or extended type whose member block holds the declaration directly.
    private static func owner(of node: Syntax) -> Swift::String? {
        guard let block = node.parent?.parent?.parent?.as(MemberBlockSyntax.self) else { return nil }
        if let actor = block.parent?.as(ActorDeclSyntax.self) { return actor.name.text }
        if let extensionDecl = block.parent?.as(ExtensionDeclSyntax.self) { return concurrencyLeafName(extensionDecl.extendedType) }
        return nil
    }
}
