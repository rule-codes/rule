#if Command
    import Command
    import Rule
    import Testing

    @testable import Rule_Command

    private func parse(
        _ argv: [Swift.String]
    ) throws(Command.Error) -> Rule.Application.CLI {
        try Command.parse(Rule.Application.CLI.self, from: argv, initial: .lint(.init()))
    }

    enum `Rule.Application.CLI Tests` {}

    extension `Rule.Application.CLI Tests` {
        @Suite
        struct Test {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Rule.Application.CLI Tests`.Test.Unit {
        @Test
        func `lint selects the lint`() throws {
            let command = try parse(["lint", "--fix"])

            guard case .lint(let lint) = command else {
                Issue.record("expected lint, got \(command)")
                return
            }
            #expect(lint.fix)
        }
    }

    extension `Rule.Application.CLI Tests`.Test.`Edge Case` {
        @Test
        func `a bare invocation names a subcommand instead of running one`() {
            #expect(throws: Command.Error.self) {
                _ = try parse([])
            }
        }

        @Test(arguments: [
            ["sync"],
            ["build"],
            ["doctor"],
            ["inventory"],
            ["dependencies"],
            ["compose", "--consumer", "a", "--dependency", "b"],
            ["restore", "--consumer", "a", "--dependency", "b"],
            ["verify", "--consumer", "a", "--dependency", "b"],
            ["context", "install"],
            ["package", "build"],
            ["coherence"],
            ["conversion", "seal"],
            ["verification", "seal"],
            ["certification", "snapshot"],
            ["architecture", "validate"],
            ["source", "measure"],
            ["lint", "run"],
            ["install"],
            ["planner", "canary"],
            ["version", "tag"],
            ["github", "token"],
            ["repository", "census"],
        ])
        func `retired command surfaces are rejected`(arguments: [Swift.String]) {
            #expect(throws: Command.Error.self) {
                _ = try parse(arguments)
            }
        }
    }
#endif
