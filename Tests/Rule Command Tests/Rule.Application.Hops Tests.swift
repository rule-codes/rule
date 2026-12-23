#if Command
    import Command
    import Rule
    import Testing

    @testable import Rule_Command

    @Test
    func `a counted hop suite is release-only and reads hops`() {
        let counted = """
            #if !os(Windows) && !DEBUG
                extension Kernel.Event.Actor {
                    @Suite(.serialized)
                    struct Performance {}
                }
                let lent = actor.hops.subtract.saturating(before)
            #endif
            """
        #expect(Rule.Application.Hops.isCountedSuite(counted))
        #expect(Rule.Application.Allocations.suite(in: counted) == "Performance")
        #expect(!Rule.Application.Hops.isCountedSuite("#if !os(Windows)\nlet x = actor.hops\n#endif\n"))
        #expect(!Rule.Application.Hops.isCountedSuite("#if !DEBUG\nlet x = 1\n#endif\n"))
    }

    @Test
    func `a missing hop suite is named as such, and other verdicts keep their line`() {
        #expect(Rule.Application.Hops.line(.noSuite).contains("counted hop suite"))
        #expect(Rule.Application.Hops.line(.pass(tests: 2)) == Rule.Application.Allocations.Verdict.pass(tests: 2).line)
    }

    @Test
    func `hops takes --lines and --check`() throws {
        let command = try Command.parse(Rule.Application.Hops.self, from: ["--lines", "--check"], initial: .init())
        #expect(command.lines)
        #expect(command.check)
        #expect(!command.all)
    }

    @Test
    func `hops takes --json`() throws {
        let command = try Command.parse(Rule.Application.Hops.self, from: ["--json"], initial: .init())
        #expect(command.json)
    }
#endif
