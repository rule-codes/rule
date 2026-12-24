#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Concurrency

    extension `Lint.Rule Tests` {
        @Suite struct `detached task Tests` {
            static func findings(_ source: Swift::String, file: Swift::String = "Sources/Consumer/File.swift") -> Swift::Int {
                `Lint.Rule Tests`.findings(Lint.Rule.`detached task`, source, file: file)
            }

            @Test func `a detached task is a finding`() {
                #expect(Self.findings("func f() { Task.detached { await work() } }") == 1)
                #expect(Self.findings("func f() { let t = Task.detached(priority: .low) { await work() } }") == 1)
                #expect(Self.findings("func f() { Task.detached(priority: .low, operation: { await work() }) }") == 1)
                #expect(Self.findings("func f() { Swift.Task.detached { } }") == 1)
                #expect(Self.findings("func f() { Task<Void, Never>.detached { } }") == 1)
            }

            @Test func `structured work, a test and another detached are not`() {
                #expect(Self.findings("@concurrent func work() async {}") == 0)
                #expect(Self.findings("func f() async { await withTaskGroup(of: Void.self) { $0.addTask { } } }") == 0)
                #expect(Self.findings("func f() { Task.detached { } }", file: "Tests/Consumer Tests/File.swift") == 0)
                #expect(Self.findings("func f() { view.detached { } }") == 0)
            }

            @Test func `a yield awaited at once is not, other awaited work is`() {
                let yields = "func f() async { await Task<Swift.Void, Never>.detached(priority: .background) "
                #expect(Self.findings(yields + "{ await Task<Never, Never>.yield() }.value }") == 0)
                #expect(Self.findings("func f() async { await Task.detached(operation: { await Task.yield() }).value }") == 0)
                #expect(Self.findings("func f() async { await Task.detached { await work() }.value }") == 1)
                #expect(Self.findings("func f() async { await Task.detached { await Task.yield(); work() }.value }") == 1)
                #expect(Self.findings("func f() { Task.detached { await Task.yield() } }") == 1)
                #expect(Self.findings("func f() async { await Task.detached { await other.yield() }.value }") == 1)
            }

            @Test func `the rule's controls hold`() {
                for outcome in Lint.Rule.`detached task`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }
#endif
