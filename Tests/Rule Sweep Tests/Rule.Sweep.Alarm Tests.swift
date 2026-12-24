#if Command
    import JSON
    import Rule
    import Testing

    @testable import Rule_Sweep

    @Suite struct `Rule.Sweep.Alarm Tests` {
        let alarm = Rule.Sweep.Alarm(check: "windows", run: "https://example.org/runs/2", now: "2026-12-24T01:00:00Z")

        @Test func `a later run keeps since when the check has not measured`() {
            let first = Rule.Sweep.Alarm(check: "windows", run: "https://example.org/runs/1", now: "2026-12-23T01:00:00Z").body(reason: "it is green", earlier: nil)
            let later = alarm.body(reason: "it has no result", earlier: first)
            #expect(later.contains("Not measured since: 2026-12-23T01:00:00Z"))
            #expect(later.contains("https://example.org/runs/2"))
            #expect(!later.contains("https://example.org/runs/1"))
        }

        @Test func `only the open issue of this check is found`() throws {
            let issues = try JSON.parse(
                #"[{"number":1,"title":"The linux check of the sweep does not measure","body":"a"},{"number":2,"title":"The windows check of the sweep does not measure","body":"b"}]"#
            )
            #expect(alarm.open(issues: issues)?.number == 2)
            #expect(alarm.open(issues: try JSON.parse("[]")) == nil)
        }

        @Test func `the machine and the check have an issue each`() throws {
            let machine = Rule.Sweep.Alarm(check: "windows", run: "https://example.org/runs/2", now: "2026-12-24T01:00:00Z", machine: true)
            #expect(machine.title != alarm.title)
            let issues = JSON.array([.object([("number", .number(3)), ("title", .string(alarm.title)), ("body", .string(""))])])
            #expect(machine.open(issues: issues) == nil)
        }
    }
#endif
