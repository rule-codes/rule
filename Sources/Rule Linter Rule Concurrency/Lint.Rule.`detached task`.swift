public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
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
            let detached = Lint.Syntax.collect(
                MemberAccessExprSyntax.self,
                in: source.tree,
                where: { node in
                    guard node.declName.baseName.text == "detached", let base = node.base else { return false }
                    return concurrencyIsTaskType(base)
                }
            )
            return detached.map(\.positionAfterSkippingLeadingTrivia).map { position in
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
    + "made for it (`Thread.Pool.shared.run`), and keep work that belongs to the caller structured "
    + "(`async let`, a task group)."

internal func concurrencyIsTaskType(_ expression: ExprSyntax) -> Swift::Bool {
    if let reference = expression.as(DeclReferenceExprSyntax.self) { return reference.baseName.text == "Task" }
    if let generic = expression.as(GenericSpecializationExprSyntax.self) { return concurrencyIsTaskType(generic.expression) }
    if let member = expression.as(MemberAccessExprSyntax.self) {
        return member.declName.baseName.text == "Task" && member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "Swift"
    }
    return false
}
