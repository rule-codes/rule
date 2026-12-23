#if Command
    import JSON
    import Rule
    import Sweep
    import Testing

    @testable import Rule_Sweep

    @Suite struct `Rule.Sweep.Proof Tests` {
        static func green() throws -> Sweep::Sweep.Result {
            try .init(json: JSON.parse(#"{"name":"alpha","owner":"stack","state":"green","detail":"its tests pass","part":"linux-1"}"#))
        }

        @Test func `a Swift Testing log proves the tests that ran, without those skipped`() {
            let log = """
                ◇ Test adds() started.
                ✔ Test adds() passed after 0.001 seconds.
                ➜ Test waits() skipped.
                ✔ Test run with 2 tests in 1 suite passed after 0.002 seconds.
                """
            #expect(Rule.Sweep.Proof(log: log) == .tests(ran: 1, passed: 1))
        }

        @Test func `the runs of each test bundle add up, an empty last one and a run named in a test's title included`() {
            let log = """
                ✔ Test run with 89 tests in 16 suites passed after 2.334 seconds.
                ◇ Test case passing 1 argument line → "✘ Test run with 3 tests in 1 suite failed after 0.1 seconds" started.
                ━ Test run with 60 tests in 14 suites passed after 0.006 seconds with 1 known issue.
                ✔ Test run with 0 tests in 0 suites passed after 0.001 seconds.
                """
            #expect(Rule.Sweep.Proof(log: log) == .tests(ran: 149, passed: 149))
        }

        @Test func `a Windows log counts XCTest and Swift Testing together`() {
            let log = """
                Test Suite 'All tests' started at 2026-12-22 01:40:35.600\r
                Test Suite 'All tests' passed at 2026-12-22 01:40:35.602\r
                \t Executed 3 tests, with 0 failures (0 unexpected) in 0.0 (0.0) seconds\r
                ✔ Test run with 4 tests in 1 suite passed after 0.002 seconds.\r
                """
            #expect(Rule.Sweep.Proof(log: log) == .tests(ran: 7, passed: 7))
        }

        @Test func `a log that counts no test proves nothing`() {
            #expect(Rule.Sweep.Proof(log: "Build complete!") == nil)
            #expect(Rule.Sweep.Proof(log: "✔ Test run with 0 tests in 0 suites passed after 0.001 seconds.") == nil)
        }

        @Test func `a report proves its modules' tests, and only skipped tests are a reason`() {
            let report = """
                <testsuite><testcase classname="A.Suite" name="one()" time="0.1" /><testcase classname="A.Suite" name="two()" time="0.1"><skipped /></testcase>
                <testcase classname="B.Suite" name="three()" time="0.1"><skipped /></testcase></testsuite>
                """
            let read = Rule.Sweep.XUnit(reports: [report])
            #expect(Rule.Sweep.Proof(modules: ["A", "B"].compactMap { read.modules[$0] }) == .tests(ran: 1, passed: 1))
            #expect(Rule.Sweep.Proof(modules: ["B"].compactMap { read.modules[$0] }) == .builds(because: "each of its 1 tests is skipped on this platform"))
            #expect(Rule.Sweep.Proof(modules: []) == nil)
        }

        @Test func `two packages' proofs add up, and tests stand above a reason`() {
            let ran = Rule.Sweep.Proof.tests(ran: 2, passed: 2)
            #expect(ran + .tests(ran: 3, passed: 3) == .tests(ran: 5, passed: 5))
            #expect(.undeclared + ran == ran)
            #expect(ran + .undeclared == ran)
        }

        @Test func `a green keeps its count or its reason`() throws {
            let tested = try Self.green().proved(by: .tests(ran: 4, passed: 4))
            #expect(tested.state == .green && tested.tests == 4 && tested.passed == 4 && tested.untested == nil)
            let built = try Self.green().proved(by: .undeclared)
            #expect(built.state == .green && built.tests == nil && built.untested == "its manifest declares no test target")
        }

        @Test func `a green without a count or a reason is not run`() throws {
            let result = try Self.green().proved(by: nil)
            #expect(result.state == .notrun)
            #expect(result.detail.contains("no test is known to have run"))
        }

        @Test func `a red needs no proof`() throws {
            var red = try Self.green()
            red.state = .red
            #expect(red.proved(by: nil) == red)
        }
    }
#endif
