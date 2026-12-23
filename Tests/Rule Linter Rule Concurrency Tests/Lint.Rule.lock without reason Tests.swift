#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Linter
    import SwiftParser
    import SwiftSyntax
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Concurrency

    extension `Lint.Rule Tests` {
        @Suite struct `lock without reason Tests` {
            static let rule = Lint.Rule.`lock without reason`

            static func findings(_ source: Swift::String, file: Swift::String = "Sources/Consumer/File.swift") -> [Diagnostic.Record] {
                rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
            }

            @Test func `a stored lock of any kind is a finding`() {
                #expect(Self.findings("final class C { let count = Mutex(0) }").map(\.message) == [Self.rule.definition?.message() ?? ""])
                #expect(Self.findings("final class C { let state: Lock<State> }").count == 1)
                #expect(Self.findings("final class C { let state: Async.Mutex<State> }").count == 1)
                #expect(Self.findings("struct S { let mutex: Kernel.Thread.Mutex }").count == 1)
                #expect(Self.findings("struct S { let mutex = Kernel.Thread.Mutex() }").count == 1)
                #expect(Self.findings("struct S { let condition: Kernel.Thread.Condition }").count == 1)
                #expect(Self.findings("struct S { let sync: Synchronizer.Blocking<State> }").count == 1)
                #expect(Self.findings("struct S { let sync = Synchronizer.Owning(State()) }").count == 1)
                #expect(Self.findings("struct S { let wait: Thread.Executor.Wait.Condvar }").count == 1)
                #expect(Self.findings("final class C { let lock = NSLock() }").count == 1)
                #expect(Self.findings("let shared = Mutex(0)").count == 1)
                #expect(Self.findings("#if os(Linux)\nlet shared = Mutex(0)\n#endif").count == 1)
                #expect(Self.findings("enum E { static let shared = Mutex(0) }").count == 1)
                #expect(Self.findings("final class C { let a = Mutex(0), b = Mutex(1) }").count == 2)
            }

            @Test func `a type named Lock that is not the generic lock is not`() {
                #expect(Self.findings("struct Signature { var lock: Lock? }").isEmpty)
                #expect(Self.findings("struct Signature { let lock: Lock }").isEmpty)
                #expect(Self.findings("struct S { let lock = Lock(action: .include, fields: nil) }").isEmpty)
                #expect(Self.findings("struct S { let lock = Lock() }").isEmpty)
                #expect(Self.findings("struct S { let state: Lock<State>? }").count == 1)
                #expect(Self.findings("struct S { let state = Lock(State()) }").count == 1)
                #expect(Self.findings("struct S { let state: Lock = Lock(State()) }").count == 1)
            }

            @Test func `the lock inside a lock's own definition is a finding`() {
                #expect(Self.findings("struct Lock<Value: ~Copyable>: ~Copyable { let spin: Lock.Spin }").count == 1)
                #expect(Self.findings("extension Kernel.Thread { struct Mutex { var raw: pthread_mutex_t } }").count == 1)
                #expect(Self.findings("final class Storage { let raw: UnsafeMutablePointer<pthread_mutex_t> }").count == 1)
                #expect(Self.findings("struct Mutex { var raw = os_unfair_lock() }").count == 1)
                #expect(Self.findings("struct Mutex { var raw: SRWLOCK }").count == 1)
            }

            @Test func `a semaphore of one permit is a finding and a larger one is not`() {
                #expect(Self.findings("final class C { let turn = Async.Semaphore(capacity: 1) }").count == 1)
                #expect(
                    Self.findings(
                        "final class C { let turn: Async.Semaphore\nlet bytes: Async.Semaphore\n"
                            + "init(n: Int) { self.turn = Async.Semaphore(capacity: 1)\nself.bytes = Async.Semaphore(capacity: n) } }"
                    ).count == 1
                )
                #expect(Self.findings("final class C { let turn = Async.Semaphore(capacity: 4) }").isEmpty)
                #expect(Self.findings("final class C { let gate = DispatchSemaphore(value: 0) }").isEmpty)
            }

            @Test func `a local lock is a finding`() {
                #expect(Self.findings("func f() { let count = Mutex(0) }").count == 1)
                #expect(Self.findings("struct S { func f() { let turn = Async.Semaphore(capacity: 1) } }").count == 1)
                #expect(Self.findings("struct S { func f() { let lock = NSLock() } }").count == 1)
                #expect(Self.findings("func f() { let waiting = unsafe Mutex<UnsafeContinuation<Void, Never>?>(nil) }").count == 1)
            }

            @Test func `a lock in a Test Support target is a finding`() {
                #expect(Self.findings("final class C { let count = Mutex(0) }", file: "Sources/Consumer Test Support/File.swift").count == 1)
                #expect(Self.findings("func f() { let count = Mutex(0) }", file: "Sources/Consumer Test Support/File.swift").count == 1)
            }

            @Test func `a computed property, a parameter and a file lock are not`() {
                #expect(Self.findings("struct S { var lock: Mutex<Int> { fatalError() } }").isEmpty)
                #expect(Self.findings("func f(_ lock: borrowing Mutex<Int>) {}").isEmpty)
                #expect(Self.findings("struct S { let lock: File.Lock }").isEmpty)
                #expect(Self.findings("actor A { var n = 0 }").isEmpty)
            }

            static func sanctioned(_ source: Swift::String, file: Swift::String = "Sources/Consumer/File.swift") -> Swift::Bool {
                let tree = Parser.parse(source: source)
                let suppression = Lint.Suppression.scan(tree: tree, converter: SourceLocationConverter(fileName: "test.swift", tree: tree))
                let lines = Self.findings(source, file: file).map(\.location.line)
                return !lines.isEmpty
                    && lines.allSatisfy { suppression.suppresses(line: $0, rule: Self.rule.id, sanctioned: Self.rule.suppression) }
            }

            @Test func `a local lock with disable next and a reason is sanctioned`() {
                #expect(
                    Self.sanctioned(
                        """
                        func never() {
                            // swift-linter:disable:next lock without reason
                            // REASON: the continuation is resumed once, from any thread.
                            let waiting = unsafe Mutex<UnsafeContinuation<Void, Never>?>(nil)
                        }
                        """
                    )
                )
            }

            @Test func `a Test Support lock with disable next and a reason is sanctioned`() {
                #expect(
                    Self.sanctioned(
                        """
                        final class Once {
                            // swift-linter:disable:next lock without reason
                            // REASON: the fault fires once, from any thread.
                            let continuation = Mutex(0)
                        }
                        """,
                        file: "Sources/Consumer Test Support/Once.swift"
                    )
                )
            }

            @Test func `disable next with a reason is sanctioned`() {
                let source = """
                    final class Counter {
                        // swift-linter:disable:next lock without reason
                        // REASON: read from synchronous code on any thread; no await inside.
                        @usableFromInline
                        let count = Mutex(0)
                    }
                    """
                let tree = Parser.parse(source: source)
                let suppression = Lint.Suppression.scan(tree: tree, converter: SourceLocationConverter(fileName: "test.swift", tree: tree))
                let line = Self.findings(source).first?.location.line
                #expect(line == 4)
                #expect(suppression.suppresses(line: Text.Line.Number(4), rule: Self.rule.id, sanctioned: Self.rule.suppression))
            }

            @Test func `a lock in a test needs a reason as well`() {
                #expect(Self.findings("final class C { let count = Mutex(0) }", file: "Tests/Consumer Tests/File.swift").count == 1)
                #expect(Self.findings("func f() { let count = Mutex(0) }", file: "Tests/Consumer Tests/File.swift").count == 1)
                #expect(
                    Self.findings(
                        "final class C {\n    // SAFETY: guards only the count.\n    let count = Mutex(0)\n}",
                        file: "Tests/Consumer Tests/File.swift"
                    ).isEmpty
                )
            }

            @Test func `the rule's controls hold`() {
                for outcome in Self.rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }

    extension `Lint.Rule Tests`.`lock without reason Tests` {
        @Test func `a lock with a SAFETY comment directly above is not a finding`() {
            #expect(Self.findings("final class C {\n    // SAFETY: guards the count only.\n    let count = Mutex(0)\n}").isEmpty)
            #expect(
                Self.findings(
                    "final class C {\n    // SAFETY: one call at a time across an await.\n    // It is held for the write.\n    @usableFromInline\n    let turn = Async.Semaphore(capacity: 1)\n}"
                )
                .isEmpty
            )
        }

        @Test func `a lock whose comment is not a SAFETY comment or is detached is a finding`() {
            #expect(Self.findings("final class C {\n    // guards the count only.\n    let count = Mutex(0)\n}").count == 1)
            #expect(Self.findings("final class C {\n    // SAFETY: guards the count only.\n\n    let count = Mutex(0)\n}").count == 1)
            #expect(Self.findings("// SAFETY: guards a.\nlet a = Mutex(0)\nlet b = Mutex(1)").count == 1)
        }
    }
#endif
