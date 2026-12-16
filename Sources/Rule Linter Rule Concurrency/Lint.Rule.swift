public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `lock without reason` = Lint.Rule(
        id: "lock without reason",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "lock without reason mutex",
                source: "final class Counter { let count = Mutex(0) }",
                path: "Sources/Concurrency Consumer/Counter.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "lock without reason kernel mutex",
                source: "struct Spin { let mutex: Kernel.Thread.Mutex\nlet condition: Kernel.Thread.Condition }",
                path: "Sources/Concurrency Consumer/Spin.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "lock without reason one permit semaphore",
                source: "final class Gate { let turn = Async.Semaphore(capacity: 1)\nlet many = Async.Semaphore(capacity: 4) }",
                path: "Sources/Concurrency Consumer/Gate.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "lock without reason local",
                source: "func f() { let count = Mutex(0) }",
                path: "Sources/Concurrency Consumer/Local.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "lock without reason computed",
                source: "struct S { var lock: Mutex<Int> { fatalError() } }\nactor A { var n = 0 }",
                path: "Sources/Concurrency Consumer/Computed.swift",
                expectation: .clean
            ),
            .init(
                id: "lock without reason in test support",
                source: "final class Probe { let count = Mutex(0) }",
                path: "Sources/Concurrency Consumer Test Support/Probe.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "lock without reason in tests",
                source: "final class Probe { let count = Mutex(0) }",
                path: "Tests/Concurrency Consumer Tests/Probe.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard concurrencyIsSourceOrTestSupportFile(source.file.name.path) else { return [] }
            let visitor = ConcurrencyStoredLockVisitor(viewMode: .sourceAccurate, local: true)
            visitor.walk(source.tree)
            return visitor.stored.map { stored in
                concurrencyRecord(
                    stored.position,
                    in: source,
                    severity: severity,
                    identifier: "lock without reason",
                    message: concurrencyLockWithoutReasonMessage
                )
            }
        }
    )
}

internal let concurrencyLockWithoutReasonMessage: Swift::String =
    "[lock without reason]: a lock that stays carries its reason at its declaration. First see whether an actor, an "
    + "atomic or single ownership removes it. If the lock stays, write `// swift-linter:disable:next lock without "
    + "reason` with a `// REASON:` that says why a lock and why this one."
