public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// Library code keeps the handle of a task it starts (rule-codes/issues#17). A `Task { … }` whose value is
    /// discarded starts work that nothing awaits, cancels or reports errors from, and it outlives its owner. Tests and
    /// executable targets (a target with a `main.swift` or an `@main` file) are not checked.
    public static let `discarded task` = Lint.Rule(
        id: "discarded task",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "discarded task statement",
                source: "func f() { Task { await save() } }",
                path: "Sources/Concurrency Consumer/Save.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "discarded task discard assignment",
                source: "func f() { _ = Task.immediate { await save() } }",
                path: "Sources/Concurrency Consumer/Save.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "discarded task stored",
                source: "final class C { var saveTask: Task<Void, Never>?\nfunc f() { saveTask = Task { await save() } } }",
                path: "Sources/Concurrency Consumer/Save.swift",
                expectation: .clean
            ),
            .init(
                id: "discarded task awaited",
                source: "func f() async { let t = Task { await save() }; await t.value }",
                path: "Sources/Concurrency Consumer/Save.swift",
                expectation: .clean
            ),
            .init(
                id: "discarded task executable target",
                source: "func f() { Task { await save() } }",
                path: "Sources/Concurrency Tool/Save.swift",
                expectation: .clean,
                files: ["Sources/Concurrency Tool/main.swift": "run()"]
            ),
            .init(
                id: "discarded task in tests",
                source: "func f() { Task { await save() } }",
                path: "Tests/Concurrency Consumer Tests/Save.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard concurrencyIsSourceFile(source.file.name.path),
                !concurrencyIsExecutable(source.path.underlying, tree: source.tree, index: source.index)
            else { return [] }
            let visitor = ConcurrencyDiscardedTaskVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            return visitor.findings.map { finding in
                concurrencyRecord(
                    finding.position,
                    in: source,
                    severity: severity,
                    identifier: "discarded task",
                    message: finding.wakesWaiters ? concurrencyDiscardedWakeTaskMessage : concurrencyDiscardedTaskMessage
                )
            }
        }
    )
}

internal let concurrencyDiscardedTaskMessage: Swift::String =
    "[discarded task]: nothing awaits, cancels or reports errors from this task, and it outlives its owner. Make the "
    + "work structured (`async let`, a task group), await it, or store the task so its owner cancels it."

internal let concurrencyDiscardedWakeTaskMessage: Swift::String =
    "[discarded task]: a task started in `onCancel:` or a `deinit` outlives its owner and nothing awaits it. Waking "
    + "cancelled waiters is synchronous: call the wake-up directly, as pool does."

/// The file belongs to an executable target: it is a `main.swift`, it declares `@main`, or its target holds a
/// `main.swift`.
internal func concurrencyIsExecutable(_ path: Swift::String, tree: SourceFileSyntax, index: Lint.Source.Index) -> Swift::Bool {
    let components = path.split(separator: "/", omittingEmptySubsequences: true)
    if components.last == "main.swift" { return true }
    if tree.statements.contains(where: { statement in
        statement.item.asProtocol((any WithAttributesSyntax).self)?.attributes.contains { element in
            element.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "main"
        } ?? false
    }) {
        return true
    }
    guard let sources = components.lastIndex(of: "Sources"), sources + 2 < components.count else { return false }
    let target = components[...(sources + 1)].joined(separator: "/")
    return index.imports.keys.contains { $0.hasSuffix(target + "/main.swift") }
}

internal final class ConcurrencyDiscardedTaskVisitor: SyntaxVisitor {
    struct Finding {
        let position: AbsolutePosition
        let wakesWaiters: Swift::Bool
    }

    var findings: [Finding] = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard Self.startsTask(node) else { return .visitChildren }
        if let item = node.parent?.as(CodeBlockItemSyntax.self) {
            guard let (discarded, wakes) = Self.discarded(item) else { return .visitChildren }
            if discarded { findings.append(Finding(position: node.positionAfterSkippingLeadingTrivia, wakesWaiters: wakes)) }
        } else if let assignment = node.parent?.as(ExprListSyntax.self)?.parent?.as(SequenceExprSyntax.self),
            let (target, compound, value) = concurrencyAssignment(assignment),
            !compound, target.is(DiscardAssignmentExprSyntax.self), value.count == 1
        {
            findings.append(
                Finding(position: assignment.positionAfterSkippingLeadingTrivia, wakesWaiters: Self.wakes(Syntax(assignment)))
            )
        }
        return .visitChildren
    }

    /// `Task { }`, `Task(priority:) { }`, `Task<Void, Never> { }` or `Task.immediate { }`.
    private static func startsTask(_ call: FunctionCallExprSyntax) -> Swift::Bool {
        if concurrencyIsTaskType(call.calledExpression) { return true }
        guard let member = call.calledExpression.as(MemberAccessExprSyntax.self), let base = member.base else { return false }
        return member.declName.baseName.text == "immediate" && concurrencyIsTaskType(base)
    }

    /// Whether the statement's value is discarded; a sole statement whose value is the body's result is not.
    private static func discarded(_ item: CodeBlockItemSyntax) -> (Swift::Bool, Swift::Bool)? {
        let wakes = Self.wakes(Syntax(item))
        guard let list = item.parent?.as(CodeBlockItemListSyntax.self), list.count == 1 else { return (true, wakes) }
        let container = list.parent
        if let closure = container?.as(ClosureExprSyntax.self) {
            return (Self.label(of: closure) == "onCancel", wakes)
        }
        if let body = container?.as(CodeBlockSyntax.self) {
            if let function = body.parent?.as(FunctionDeclSyntax.self) {
                guard let returned = function.signature.returnClause?.type else { return (true, wakes) }
                return (["Void", "()"].contains(returned.trimmedDescription), wakes)
            }
            if body.parent?.is(AccessorDeclSyntax.self) == true { return (false, wakes) }
            return (true, wakes)
        }
        if container?.is(AccessorBlockSyntax.self) == true { return (false, wakes) }
        return (true, wakes)
    }

    private static func label(of closure: ClosureExprSyntax) -> Swift::String? {
        if let argument = closure.parent?.as(LabeledExprSyntax.self) { return argument.label?.text }
        if let trailing = closure.parent?.as(MultipleTrailingClosureElementSyntax.self) { return trailing.label.text }
        return nil
    }

    /// The task is started inside `onCancel:` or a `deinit`.
    private static func wakes(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if candidate.is(DeinitializerDeclSyntax.self) { return true }
            if let closure = candidate.as(ClosureExprSyntax.self), label(of: closure) == "onCancel" { return true }
            if candidate.is(FunctionDeclSyntax.self) { return false }
            current = candidate.parent
        }
        return false
    }
}
