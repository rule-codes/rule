#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Concurrency

    extension `Lint.Rule Tests` {
        @Suite struct `nonstandard lock Tests` {
            static let rule = Lint.Rule.`nonstandard lock`

            static func findings(_ source: Swift::String, file: Swift::String = "Sources/Consumer/File.swift") -> [Diagnostic.Record] {
                rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
            }

            @Test func `a stored lock other than Mutex and Lock is a finding`() {
                #expect(
                    Self.findings("final class C { let state: Async.Mutex<State> }").map(\.message)
                        == [Self.rule.definition?.message() ?? ""]
                )
                #expect(Self.findings("final class C { let state = Async.Mutex(State()) }").count == 1)
                #expect(Self.findings("final class C { let state = Async.Mutex<State>.init(State()) }").count == 1)
                #expect(Self.findings("struct S { let state: Ownership.Mutable<Async.Mutex<State>>.Unchecked }").count == 1)
                #expect(Self.findings("final class C { var state: Async.Mutex<State>? }").count == 1)
                #expect(Self.findings("let shared = Async.Mutex(0)").count == 1)
                #expect(Self.findings("enum E { static let shared = Async.Mutex(0) }").count == 1)
                #expect(
                    Self.findings("final class C { let lock = NSLock() }").map(\.message)
                        == [Self.rule.definition?.message(case: "bare lock") ?? ""]
                )
                #expect(Self.findings("final class C { let lock = OSAllocatedUnfairLock(initialState: 0) }").count == 1)
            }

            @Test func `a semaphore of one permit stored as a lock is a finding`() {
                #expect(Self.findings("final class C { let gate = DispatchSemaphore(value: 1) }").count == 1)
                #expect(Self.findings("final class C { let gate: DispatchSemaphore\ninit() { self.gate = DispatchSemaphore(value: 1) } }").count == 1)
                #expect(Self.findings("final class C { let gate: DispatchSemaphore\ninit() { gate = DispatchSemaphore(value: 0) } }").isEmpty)
                #expect(Self.findings("final class C { let gate = DispatchSemaphore(value: 0) }").isEmpty)
            }

            @Test func `a generic class that only boxes a lock is a finding`() {
                #expect(
                    Self.findings("final class Shared<Value>: Sendable { let mutex: Mutex<Value> }").map(\.message)
                        == [Self.rule.definition?.message(case: "box") ?? ""]
                )
                #expect(Self.findings("final class Shared<Value> { private let lock = Lock<Value>(value)\nfunc read() {} }").count == 1)
                #expect(
                    Self.findings(
                        "final class Shared<Value: Sendable> { let mutex: Mutex<Value>\nvar value: Value { mutex.withLock { $0 } } }",
                        file: "Sources/Consumer Test Support/Shared.swift"
                    ).count == 1
                )
                #expect(Self.findings("final class Shared<Value> { let mutex: Async.Mutex<Value> }").count == 2)
            }

            @Test func `Mutex, Lock, a class with other state and a local are not`() {
                #expect(Self.findings("final class C { let state = Lock(State())\nlet count: Mutex<Int> }").isEmpty)
                #expect(Self.findings("final class C { let count: Synchronization.Mutex<Int> }").isEmpty)
                #expect(Self.findings("final class Channel<Element> { let state: Mutex<State> }").isEmpty)
                #expect(Self.findings("final class Cache<Key, Value> { let state: Mutex<[Key: Value]> }").isEmpty)
                #expect(Self.findings("final class Shared<Value> { let mutex: Mutex<Value>\nlet name: String }").isEmpty)
                #expect(Self.findings("struct Shared<Value>: ~Copyable { let mutex: Mutex<Value> }").isEmpty)
                #expect(Self.findings("final class Shared { let mutex: Mutex<Int> }").isEmpty)
                #expect(Self.findings("struct S { let mutex: Kernel.Thread.Mutex }").isEmpty)
                #expect(Self.findings("func f() { let state = Async.Mutex(0) }").isEmpty)
                #expect(Self.findings("struct S { var state: Async.Mutex<Int> { fatalError() } }").isEmpty)
                #expect(Self.findings("final class C { let state: Async.Mutex<Int> }", file: "Tests/Consumer Tests/File.swift").count == 1)
            }

            @Test func `a recursive lock is a finding, and lock without reason covers it too`() {
                for source in [
                    "final class C { let lock: NSRecursiveLock }",
                    "final class C { let lock = NSRecursiveLock() }",
                    "public final class C { public let lock = Foundation.NSRecursiveLock() }",
                ] {
                    #expect(Self.findings(source).map(\.message) == [Self.rule.definition?.message(case: "recursive lock") ?? ""])
                    let stated = Lint.Rule.`lock without reason`.observe(
                        Lint.Source.parsed(from: source, file: Lint.Source.Name("Sources/Consumer/File.swift")),
                        .warning
                    )
                    #expect(stated.findings.count == 1)
                }
            }

            @Test func `the rule's controls hold`() {
                for outcome in Self.rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }
#endif
