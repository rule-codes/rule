#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Concurrency

    extension `Lint.Rule Tests` {
        @Suite struct `legacy lock Tests` {
            static func findings(_ source: Swift::String, file: Swift::String = "Sources/Consumer/File.swift") -> Swift::Int {
                `Lint.Rule Tests`.findings(Lint.Rule.`legacy lock`, source, file: file)
            }

            @Test func `a bare lock is a finding`() {
                #expect(Self.findings("let lock = NSLock()") == 1)
                #expect(Self.findings("let lock = NSRecursiveLock()") == 1)
                #expect(Self.findings("let condition = NSCondition()") == 1)
                #expect(Self.findings("var l = os_unfair_lock()") == 1)
                #expect(Self.findings("var l: os_unfair_lock = os_unfair_lock()") == 1)
                #expect(Self.findings("let p: UnsafeMutablePointer<pthread_mutex_t> = .allocate(capacity: 1)") == 1)
                #expect(Self.findings("var rw = pthread_rwlock_t()") == 1)
                #expect(Self.findings("func f() { objc_sync_enter(self) }") == 1)
                #expect(Self.findings("let lock = OSAllocatedUnfairLock(uncheckedState: State())") == 1)
                #expect(Self.findings("let gate = DispatchSemaphore(value: 1)") == 1)
            }

            @Test func `a recursive lock gets the advice for one`() {
                let rule = Lint.Rule.`legacy lock`
                for source in ["let lock = NSRecursiveLock()", "final class C { let lock: NSRecursiveLock }"] {
                    let findings = rule.observe(
                        Lint.Source.parsed(from: source, file: Lint.Source.Name("Sources/Consumer/File.swift")),
                        .warning
                    ).findings
                    #expect(findings.map(\.message) == [rule.definition?.message(case: "recursive lock") ?? ""])
                }
            }

            @Test func `a serial queue used with sync in its type is a finding`() {
                #expect(
                    Self.findings("final class C { let queue = DispatchQueue(label: \"c\")\nvar n = 0\nfunc f() { queue.sync { n += 1 } } }") == 1
                )
                #expect(
                    Self.findings("final class C { let queue = DispatchQueue(label: \"c\")\nfunc f() { self.queue.sync { } } }") == 1
                )
                #expect(
                    Self.findings(
                        "final class C { let queue = DispatchQueue(label: \"c\", attributes: .concurrent)\nfunc f() { queue.sync { } } }"
                    ) == 0
                )
                #expect(Self.findings("final class C { let queue = DispatchQueue(label: \"c\")\nfunc f() { queue.async { } } }") == 0)
            }

            @Test func `a Void lock beside a stored var is a finding`() {
                #expect(Self.findings("final class C { let m = Mutex<Void>(())\nvar count = 0 }") == 1)
                #expect(Self.findings("final class C { let m: Lock<Void>\nvar count = 0 }") == 1)
                #expect(Self.findings("final class C { let m = Lock(())\nvar count: Int { 0 } }") == 0)
                #expect(Self.findings("final class C { let m = Mutex<Void>(())\nlet count = 0 }") == 0)
            }

            @Test func `an owning lock, an actor, a test and other semaphores are not`() {
                #expect(Self.findings("let state = Lock(State())") == 0)
                #expect(Self.findings("let m = Mutex(0)") == 0)
                #expect(Self.findings("actor A { var n = 0 }") == 0)
                #expect(Self.findings("let gate = DispatchSemaphore(value: 0)") == 0)
                #expect(Self.findings("let lock = NSLock()", file: "Tests/Consumer Tests/File.swift") == 0)
                #expect(Self.findings("let lock = NSLock()", file: "Sources/Consumer Test Support/File.swift") == 0)
            }

            @Test func `the rule's controls hold`() {
                for outcome in Lint.Rule.`legacy lock`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }
#endif
