public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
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
            ConcurrencyStateSplit.positions(in: source.tree).sorted().map { position in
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

internal enum ConcurrencyStateSplit {
}

extension ConcurrencyStateSplit {
    static func positions(in tree: SourceFileSyntax) -> Swift::Set<AbsolutePosition> {
        let actors = concurrencyActors(in: tree)
        var positions: Swift::Set<AbsolutePosition> = []
        for node in Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree) {
            guard let body = node.body else { continue }
            let parameters = node.signature.parameterClause.parameters
            let names = Swift::Set(parameters.map { ($0.secondName ?? $0.firstName).text })
            if let isolated = parameters.first(where: isIsolated) {
                let walker = ConcurrencyStateSplitWalker(properties: [], isolated: (isolated.secondName ?? isolated.firstName).text)
                walker.walk(body)
                positions.formUnion(walker.positions)
                continue
            }
            let isStatic = node.modifiers.contains {
                [.keyword(.static), .keyword(.class), .keyword(.nonisolated)].contains($0.name.tokenKind)
            }
            guard !isStatic, let owner = owner(of: Syntax(node)), let properties = actors[owner] else { continue }
            let walker = ConcurrencyStateSplitWalker(properties: properties.subtracting(names), isolated: nil)
            walker.walk(body)
            positions.formUnion(walker.positions)
        }
        return positions
    }

    private static func isIsolated(_ parameter: FunctionParameterSyntax) -> Swift::Bool {
        guard let attributed = parameter.type.as(AttributedTypeSyntax.self) else { return false }
        return attributed.specifiers.contains { $0.trimmedDescription == "isolated" }
    }

    private static func owner(of node: Syntax) -> Swift::String? {
        guard let block = node.parent?.parent?.parent?.as(MemberBlockSyntax.self) else { return nil }
        if let actor = block.parent?.as(ActorDeclSyntax.self) { return actor.name.text }
        if let extensionDecl = block.parent?.as(ExtensionDeclSyntax.self) { return concurrencyLeafName(extensionDecl.extendedType) }
        return nil
    }
}
