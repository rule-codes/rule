import Command
import Institute_Model
import Testing

@testable import Institute_Command

/// Parses one argv through the `rule` router, exactly as its `main.swift` does.
private func rule(_ argv: [Swift.String]) throws(Command.Error) -> Institute.Application.Rule {
    try Command.parse(Institute.Application.Rule.self, from: argv, initial: .codes(.lint(.init())))
}

@Suite
struct `Institute.Application.Rule Tests` {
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
