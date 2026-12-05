public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// No detached tasks outside tests (rule-codes/issues#12). `Task.detached` drops the caller's priority, task-local
    /// values and isolation, and nothing awaits or cancels it unless its handle is kept.
    public static let `detached task` = Lint.Rule(
        id: "detached task",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "detached task in sources",
                source: "func f() { Task.detached { await work() } }",
                path: "Sources/Concurrency Consumer/Work.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "detached task concurrent function",
                source: "@concurrent func work() async {}\nfunc f() async { async let x = work(); await x }",
                path: "Sources/Concurrency Consumer/Work.swift",
                expectation: .clean
            ),
            .init(
                id: "detached task in tests",
                source: "func f() { Task.detached { await work() } }",
                path: "Tests/Concurrency Consumer Tests/Work.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard concurrencyIsSourceFile(source.file.name.path) else { return [] }
            let visitor = ConcurrencyDetachedTaskVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            return visitor.positions.map { position in
                concurrencyRecord(
                    position,
                    in: source,
                    severity: severity,
                    identifier: "detached task",
                    message: concurrencyDetachedTaskMessage
                )
            }
        }
    )
}

internal let concurrencyDetachedTaskMessage: Swift::String =
    "[detached task]: `Task.detached` drops the caller's priority, task-local values and isolation, and nothing "
    + "awaits or cancels it. Mark work that leaves the caller's actor `@concurrent`, run blocking work on a thread "
    + "made for it (`Kernel.Thread.Pool.shared.run`), and keep work that belongs to the caller structured "
    + "(`async let`, a task group)."

internal final class ConcurrencyDetachedTaskVisitor: SyntaxVisitor {
    var positions: [AbsolutePosition] = []

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        guard node.declName.baseName.text == "detached", let base = node.base, concurrencyIsTaskType(base) else {
            return .visitChildren
        }
        positions.append(node.positionAfterSkippingLeadingTrivia)
        return .visitChildren
    }
}

/// `Task`, `Swift.Task` or `Task<Success, Failure>` as an expression.
internal func concurrencyIsTaskType(_ expression: ExprSyntax) -> Swift::Bool {
    if let reference = expression.as(DeclReferenceExprSyntax.self) { return reference.baseName.text == "Task" }
    if let generic = expression.as(GenericSpecializationExprSyntax.self) { return concurrencyIsTaskType(generic.expression) }
    if let member = expression.as(MemberAccessExprSyntax.self) {
        return member.declName.baseName.text == "Task" && member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "Swift"
    }
    return false
}
