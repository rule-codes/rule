public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// Code that waits takes a clock, so a test runs it on a test clock and never actually sleeps (#246). `Task.yield`
    /// is the same guess in another form, so it is a finding in tests, and in sources outside an `AsyncSequence`,
    /// async iterator or executor implementation (rule-codes/issues#13).
    public static let `task sleep` = Lint.Rule(
        id: "task sleep",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "task sleep in sources",
                source: "func poll() async throws { try await Task.sleep(for: .seconds(2)) }",
                path: "Sources/Idiom Consumer/Poll.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "task sleep thread sleep in sources",
                source: "func wait() { Thread.sleep(forTimeInterval: 1) }",
                path: "Sources/Idiom Consumer/Wait.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "task sleep on an injected clock",
                source: "func poll<C: Clock<Duration>>(clock: C) async throws { try await clock.sleep(for: .seconds(2)) }",
                path: "Sources/Idiom Consumer/Poll.swift",
                expectation: .clean
            ),
            .init(
                id: "task sleep in tests",
                source: "func poll() async throws { try await Task.sleep(for: .seconds(2)) }",
                path: "Tests/Idiom Consumer Tests/Poll.swift",
                expectation: .clean
            ),
            .init(
                id: "task sleep yield in a test",
                source: "@Test func sends() async { store.send(.x); await Task.yield(); #expect(store.x) }",
                path: "Tests/Idiom Consumer Tests/Store Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "task sleep yield loop in sources",
                source: "func settle() async { for _ in 0..<10 { await Task.yield() } }",
                path: "Sources/Idiom Consumer/Settle.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "task sleep yield in an async iterator",
                source: "struct Ticks: AsyncIteratorProtocol { mutating func next() async -> Int? { await Task.yield(); return 1 } }",
                path: "Sources/Idiom Consumer/Ticks.swift",
                expectation: .clean
            ),
            .init(
                id: "task sleep awaited handle in a test",
                source: "@Test func sends() async { await store.send(.x).value }",
                path: "Tests/Idiom Consumer Tests/Store Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let path = source.file.name.path
            let isSource = path.hasPrefix("Sources/") || path.contains("/Sources/")
            let isTest = path.hasPrefix("Tests/") || path.contains("/Tests/")
            guard isSource || isTest else {
                return []
            }
            let visitor = IdiomTaskSleepVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter,
                sleeps: isSource,
                index: source.index
            )
            visitor.walk(source.tree)
            return visitor.matches
        }
    )
}

internal let idiomTaskSleepMessage: Swift::String =
    "[task sleep]: `Task.sleep` and `Thread.sleep` wait on the wall clock, so a test of this code waits too. Take a "
    + "`Clock` (a parameter or a dependency) and sleep on it; a test passes a test clock and never sleeps."

internal let idiomTaskYieldMessage: Swift::String =
    "[task sleep]: `Task.yield` hands control to whatever runs next and hopes the awaited work has finished, which "
    + "depends on the machine. Await the work's own handle (the task a send returns, a stored task's `.value`), "
    + "advance an immediate or test clock, or declare the endpoint `nonisolated(nonsending)` so a stub answers without "
    + "suspending."

/// The protocols whose implementations may yield: an async sequence or iterator, or an executor.
private let idiomYieldingProtocols: Swift::Set<Swift::String> = [
    "AsyncSequence", "AsyncIteratorProtocol", "Executor", "SerialExecutor", "TaskExecutor",
]

internal final class IdiomTaskSleepVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []

    let sleeps: Swift::Bool
    let index: Lint.Source.Index

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        sleeps: Swift::Bool = true,
        index: Lint.Source.Index = .init()
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.sleeps = sleeps
        self.index = index
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            let base = member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text
        else { return .visitChildren }
        let message: Swift::String
        switch member.declName.baseName.text {
        case "sleep" where sleeps && (base == "Task" || base == "Thread"):
            message = idiomTaskSleepMessage

        case "yield" where base == "Task" && !(sleeps && implementsYieldingProtocol(Syntax(node))):
            message = idiomTaskYieldMessage

        default:
            return .visitChildren
        }
        let location = converter.location(for: node.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "task sleep",
                message: message
            )
        )
        return .visitChildren
    }

    /// The call sits in a type or extension that conforms, here or elsewhere in the package, to an async sequence or
    /// iterator protocol or an executor protocol.
    private func implementsYieldingProtocol(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            let declared: (name: Swift::String, clause: InheritanceClauseSyntax?)? =
                if let decl = candidate.as(StructDeclSyntax.self) {
                    (decl.name.text, decl.inheritanceClause)
                } else if let decl = candidate.as(ClassDeclSyntax.self) {
                    (decl.name.text, decl.inheritanceClause)
                } else if let decl = candidate.as(ActorDeclSyntax.self) {
                    (decl.name.text, decl.inheritanceClause)
                } else if let decl = candidate.as(EnumDeclSyntax.self) {
                    (decl.name.text, decl.inheritanceClause)
                } else if let decl = candidate.as(ExtensionDeclSyntax.self) {
                    (decl.extendedType.trimmedDescription, decl.inheritanceClause)
                } else {
                    nil
                }
            if let declared {
                let written =
                    declared.clause?.inheritedTypes.map { inherited in
                        inherited.type.trimmedDescription.split(separator: ".").last.map(Swift::String.init) ?? ""
                    } ?? []
                let conformances = Swift::Set(written).union(index.protocols(reachableFrom: declared.name))
                if !conformances.isDisjoint(with: idiomYieldingProtocols) { return true }
            }
            current = candidate.parent
        }
        return false
    }
}
