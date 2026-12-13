public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `nonstandard lock` = Lint.Rule(
        id: "nonstandard lock",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "nonstandard lock async mutex",
                source: "final class Cache { let state: Async.Mutex<State> }",
                path: "Sources/Concurrency Consumer/Cache.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nonstandard lock NSLock",
                source: "final class Cache { let lock = NSLock() }",
                path: "Sources/Concurrency Consumer/Cache.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nonstandard lock semaphore as a lock",
                source: "final class Cache { let gate = DispatchSemaphore(value: 1) }",
                path: "Sources/Concurrency Consumer/Cache.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nonstandard lock box class",
                source: "final class Shared<Value>: Sendable { let mutex: Mutex<Value> }",
                path: "Sources/Concurrency Consumer Test Support/Shared.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nonstandard lock mutex and lock",
                source: "final class Counter { let state = Lock(State())\nlet count: Mutex<Int> }\n"
                    + "final class Channel<Element> { let state: Mutex<State> }",
                path: "Sources/Concurrency Consumer/Counter.swift",
                expectation: .clean
            ),
            .init(
                id: "nonstandard lock in tests",
                source: "final class Probe { let state: Async.Mutex<Int> }",
                path: "Tests/Concurrency Consumer Tests/Probe.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let path = source.file.name.path
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else { return [] }
            let visitor = ConcurrencyStoredLockVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            let kinds: [(AbsolutePosition, Swift::String)] =
                visitor.stored.compactMap { stored in
                    switch stored.kind {
                    case .async: (stored.position, concurrencyNonstandardLockMessage)
                    case .foundation, .dispatch: (stored.position, concurrencyNonstandardBareLockMessage)
                    case .owning, .other: nil
                    }
                } + visitor.boxes.map { ($0, concurrencyNonstandardLockBoxMessage) }
            return kinds.sorted { $0.0 < $1.0 }.map { position, message in
                concurrencyRecord(position, in: source, severity: severity, identifier: "nonstandard lock", message: message)
            }
        }
    )
}

internal let concurrencyNonstandardLockMessage: Swift::String =
    "[nonstandard lock]: a kept lock that owns its value is the standard library's `Mutex`. Store `Mutex<Value>` here; "
    + "write `Lock<Value>` only in a package that must build on Embedded."

internal let concurrencyNonstandardBareLockMessage: Swift::String =
    "[nonstandard lock]: this lock owns no value, so the compiler checks nothing that crosses it. Put the state it "
    + "guards inside the standard library's `Mutex<Value>` (`Lock<Value>` only in a package that must build on "
    + "Embedded) and store that."

internal let concurrencyNonstandardLockBoxMessage: Swift::String =
    "[nonstandard lock]: this generic class only boxes a lock. A lock that several owners share sits inside the class "
    + "they share: store `Mutex<Value>` in that class and remove this one."
