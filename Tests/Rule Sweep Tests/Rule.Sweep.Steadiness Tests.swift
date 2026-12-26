#if Command
    import JSON
    import Rule
    import Sweep
    import Testing

    @testable import Rule_Sweep

    @Suite struct `Rule.Sweep.Steadiness Tests` {
        static func result(_ state: Sweep.State, content: Swift.String = "c", compiler: Swift.String = "6.4", _ attempts: [Sweep.Attempt]) -> Sweep.Result {
            .init(
                name: "alpha",
                owner: "stack",
                state: state,
                detail: "",
                part: "linux-1",
                tests: 4,
                passed: 4,
                measurement: .init(content: content, beneath: [:], outside: [:], compiler: compiler, machine: "m", check: "k"),
                attempts: attempts
            )
        }

        static let failed = Sweep.Attempt(kind: .failed, detail: "a", tests: ["A/a()"])
        static let passed = Sweep.Attempt(kind: .passed, detail: "")
        static let network = Sweep.Attempt(kind: .network, detail: "")

        @Test func `a test that failed in one sweep and passes in the next on the same content is unstable, and no further run clears it`() throws {
            var steadiness = Rule.Sweep.Steadiness()
            let settled1 = steadiness.settle(Self.result(.red, [Self.failed]))
            #expect(settled1.unstable == nil)
            for _ in 0..<3 {
                let later = steadiness.settle(Self.result(.green, [Self.passed]))
                #expect(later.state == .red)
                #expect(later.unstable == ["A/a()"])
                #expect(later.detail.contains("A/a()"))
                steadiness = .init(lines: steadiness.lines)
            }
            let settled2 = steadiness.settle(Self.result(.green, compiler: "6.5", [Self.passed]))
            #expect(settled2.unstable == ["A/a()"])
        }

        @Test func `a test that passed before and fails now on the same content is unstable`() {
            var steadiness = Rule.Sweep.Steadiness()
            let settled3 = steadiness.settle(Self.result(.green, [Self.passed]))
            #expect(settled3.state == .green)
            let settled4 = steadiness.settle(Self.result(.red, [Self.failed]))
            #expect(settled4.unstable == ["A/a()"])
        }

        @Test func `new content clears the mark, and a failure under another compiler makes none`() {
            var steadiness = Rule.Sweep.Steadiness()
            var marked = Self.result(.red, [Self.failed, Self.passed])
            marked.unstable = ["A/a()"]
            let settled5 = steadiness.settle(marked)
            #expect(settled5.unstable == ["A/a()"])
            let settled6 = steadiness.settle(Self.result(.green, content: "d", [Self.passed]))
            #expect(settled6.state == .green)
            let settled7 = steadiness.settle(Self.result(.red, content: "e", [Self.failed]))
            #expect(settled7.unstable == nil)
            let settled8 = steadiness.settle(Self.result(.green, content: "e", compiler: "6.5", [Self.passed]))
            #expect(settled8.state == .green)
        }

        @Test func `three attempts in a row that the machine or the network failed raise an alarm, over several sweeps too`() {
            var steadiness = Rule.Sweep.Steadiness()
            _ = steadiness.settle(Self.result(.notrun, [Self.network, Self.network]))
            #expect(steadiness.outage(among: []) == nil)
            _ = steadiness.settle(Self.result(.notrun, []))
            _ = steadiness.settle(Self.result(.notrun, [Self.network]))
            #expect(steadiness.outage(among: ["stack/alpha"])?.contains("stack/alpha") == true)
            #expect(steadiness.outage(among: ["stack/beta"]) == nil)
            _ = steadiness.settle(Self.result(.green, [Self.network, Self.passed]))
            #expect(steadiness.outage(among: []) == nil)
        }

        @Test func `a repository the runner may no longer read ends the count of outages`() {
            var steadiness = Rule.Sweep.Steadiness()
            _ = steadiness.settle(Self.result(.notrun, [Self.network, Self.network, Self.network]))
            #expect(steadiness.outage(among: []) != nil)
            _ = steadiness.settle(Self.result(.notrun, [.init(kind: .failed, detail: "its checkout is \(Rule.Sweep.Outage.unreadable)")]))
            #expect(steadiness.outage(among: []) == nil)
        }

        @Test func `two lines of one repository, kept from two sweeps at once, are read as one`() {
            var one = Rule.Sweep.Steadiness()
            _ = one.settle(Self.result(.red, [Self.failed]))
            var other = Rule.Sweep.Steadiness()
            _ = other.settle(Self.result(.green, [Self.passed]))
            var both = Rule.Sweep.Steadiness(lines: one.lines + other.lines)
            #expect(both.lines.count == 1)
            let settled9 = both.settle(Self.result(.green, [Self.passed]))
            #expect(settled9.unstable == ["A/a()"])
        }

        @Test func `a first failure is one before the last attempt that the package caused`() {
            #expect(Self.result(.green, [Self.failed, Self.passed]).failedFirst)
            #expect(!Self.result(.green, [Self.network, Self.passed]).failedFirst)
            #expect(!Self.result(.red, [Self.failed]).failedFirst)
        }

        @Test func `an unstable result is never reused, and a reused one adds no attempt`() {
            var unstable = Self.result(.red, [Self.failed, Self.passed])
            unstable.unstable = ["A/a()"]
            #expect(!Rule.Sweep.Stored.decides(unstable))
            #expect(Rule.Sweep.Stored.decides(Self.result(.red, [Self.failed])))
            var reused = Self.result(.green, [Self.failed, Self.passed])
            reused.origin = .init(run: "run/1", at: "2026-12-24T10:00:00Z")
            #expect(!reused.failedFirst)
        }
    }
#endif
