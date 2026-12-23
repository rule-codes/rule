#if Command
    import Command
    import Rule
    import Testing

    @testable import Rule_Command

    private func rule(_ argv: [Swift.String]) throws(Command.Error) -> Rule.Application.Program {
        try Command.parse(Rule.Application.Program.self, from: argv, initial: .codes(.lint(.init())))
    }

    @Suite
    struct `Rule.Application.Program Tests` {
        @Test
        func `rule codes ci forwards its arguments`() throws {
            guard case .codes(.ci(let command)) = try rule(["codes", "ci", "--", "package", "validate", "--repository", "rule-codes/buffer"]) else {
                Issue.record("rule codes ci parsed as another verb")
                return
            }
            #expect(Array(command.arguments.suffix(3)) == ["validate", "--repository", "rule-codes/buffer"])
        }

        @Test
        func `rule codes lint takes its flags`() throws {
            guard case .codes(.lint(let command)) = try rule(["codes", "lint", "--fix"]) else {
                Issue.record("rule codes lint parsed as another verb")
                return
            }
            #expect(command.fix)
        }

        @Test
        func `rule alone and rule codes alone name a subcommand instead of running one`() {
            #expect(throws: Command.Error.self) { _ = try rule([]) }
            #expect(throws: Command.Error.self) { _ = try rule(["codes"]) }
            #expect(throws: Command.Error.self) { _ = try rule(["ci"]) }
        }
    }
#endif
