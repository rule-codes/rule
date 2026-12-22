public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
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
                expectation: .findings(1)
            ),
            .init(
                id: "task sleep timed waits in tests",
                source: "func wait() async throws { usleep(10); group.wait(timeout: .now()); try await ContinuousClock().sleep(for: .seconds(1)) }",
                path: "Tests/Idiom Consumer Tests/Wait.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "task sleep on a test clock",
                source: "@Test func waits() async throws { try await clock.sleep(for: .seconds(1)) }",
                path: "Tests/Idiom Consumer Tests/Wait Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "task sleep in an owner's live tests",
                source: "@Test func waits() async throws { try await Task.sleep(for: .seconds(1)) }",
                path: "Tests/Idiom Consumer Live Tests/Wait Tests.swift",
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
                id: "task sleep yield in a task with an executor preference",
                source: "@Test func drains() async { await Task(executorPreference: pool) { for _ in 0..<8 { await Task.yield() } }.value }",
                path: "Tests/Idiom Consumer Tests/Pool Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "task sleep yield in a group task with an executor preference",
                source: "func fill(_ group: inout TaskGroup<Void>) { group.addTask(executorPreference: pool) { await Task.yield() } }",
                path: "Tests/Idiom Consumer Tests/Pool Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "task sleep yield in a task without an executor preference",
                source: "@Test func drains() async { await Task { await Task.yield() }.value }",
                path: "Tests/Idiom Consumer Tests/Pool Tests.swift",
                expectation: .findings(1)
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
            let components = path.split(separator: "/")
            let isLive = isTest && components.dropLast().contains { $0.hasSuffix(" Live Tests") }
            guard isSource || isTest, !isLive else {
                return []
            }
            let index = source.index
            return Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree).compactMap { node in
                idiomTaskSleepReport(for: node, isSource: isSource, index: index).map { message in
                    let isCounted = isTest && message != idiomTaskYieldMessage
                    return source.record(at: node, severity: isCounted ? .note : severity, identifier: "task sleep", message: message)
                }
            }
        }
    )
}

internal let idiomTaskSleepMessage: Swift::String =
    "[task sleep]: `Task.sleep` and `Thread.sleep` wait on the wall clock, so a test of this code waits too. Take a "
    + "`Clock` (a parameter or a dependency) and sleep on it; a test passes a test clock and never sleeps."

internal let idiomTimedWaitMessage: Swift::String =
    "[task sleep]: this test waits on the wall clock, so it is slow and still a guess. Pass a test clock and advance "
    + "it, or await the work's own handle."

internal let idiomTaskYieldMessage: Swift::String =
    "[task sleep]: `Task.yield` hands control to whatever runs next and hopes the awaited work has finished, which "
    + "depends on the machine. Await the work's own handle (the task a send returns, a stored task's `.value`), "
    + "advance an immediate or test clock, or declare the endpoint `nonisolated(nonsending)` so a stub answers without "
    + "suspending."

private let idiomYieldingProtocols: Swift::Set<Swift::String> = [
    "AsyncSequence", "AsyncIteratorProtocol", "Executor", "SerialExecutor", "TaskExecutor",
]

private func idiomTaskSleepReport(
    for node: FunctionCallExprSyntax,
    isSource: Swift::Bool,
    index: Lint.Source.Index
) -> Swift::String? {
    if !isSource, idiomWaitsOnTheWallClock(node) { return idiomTimedWaitMessage }
    guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
        let base = member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text
    else { return nil }
    switch member.declName.baseName.text {
    case "sleep" where base == "Task" || base == "Thread":
        return idiomTaskSleepMessage

    case "yield"
    where base == "Task" && !idiomRunsOnAPreferredExecutor(Syntax(node))
        && !(isSource && idiomImplementsYieldingProtocol(Syntax(node), index: index)):
        return idiomTaskYieldMessage

    default:
        return nil
    }
}

private func idiomWaitsOnTheWallClock(_ node: FunctionCallExprSyntax) -> Swift::Bool {
    if let function = node.calledExpression.as(DeclReferenceExprSyntax.self) {
        return ["sleep", "usleep", "nanosleep"].contains(function.baseName.text)
    }
    guard let member = node.calledExpression.as(MemberAccessExprSyntax.self) else { return false }
    let clocks = ["ContinuousClock", "SuspendingClock", ".continuous", ".suspending"]
    let base = member.base?.trimmedDescription ?? ""
    switch member.declName.baseName.text {
    case "sleep": return clocks.contains { base == $0 || base.hasSuffix($0 + "()") }
    case "wait": return node.arguments.contains { $0.label?.text == "timeout" }
    default: return false
    }
}

private func idiomRunsOnAPreferredExecutor(_ node: Syntax) -> Swift::Bool {
    var current = node.parent
    while let candidate = current, !candidate.is(ClosureExprSyntax.self) {
        current = candidate.parent
    }
    var holder = current?.parent
    while let candidate = holder, !candidate.is(FunctionCallExprSyntax.self) {
        guard candidate.is(LabeledExprSyntax.self) || candidate.is(LabeledExprListSyntax.self) else { return false }
        holder = candidate.parent
    }
    return holder?.as(FunctionCallExprSyntax.self)?.arguments
        .contains { $0.label?.text == "executorPreference" } == true
}

private func idiomImplementsYieldingProtocol(_ node: Syntax, index: Lint.Source.Index) -> Swift::Bool {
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
