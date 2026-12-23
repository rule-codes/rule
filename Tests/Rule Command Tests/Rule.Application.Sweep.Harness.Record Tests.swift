#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Harness.Record {
        @Suite struct Test {
            @Test
            func `the harness record is named by tool, start and run`() {
                let name = Rule.Application.Sweep.Harness.Record.name(tool: "fix", started: "2026-12-21T01:02:03Z", run: "https://github.com/o/r/actions/runs/42")
                #expect(name == "harness-fix-2026-12-21T010203Z-42.json")
            }
        }
    }
#endif
