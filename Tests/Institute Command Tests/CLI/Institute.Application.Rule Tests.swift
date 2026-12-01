import Command
import Institute_Model
import Testing

@testable import Institute_Command

/// Parses one argv through the `rule` router, exactly as its `main.swift` does.
private func rule(_ argv: [Swift.String]) throws(Command.Error) -> Institute.Application.Rule {
    try Command.parse(Institute.Application.Rule.self, from: argv, initial: .codes(.install(.init())))
}

/// Parses one argv through the `institute` router, the old spelling.
private func institute(_ argv: [Swift.String]) throws(Command.Error) -> Institute.Application.CLI {
    try Command.parse(Institute.Application.CLI.self, from: argv, initial: .install(.init()))
}

@Suite
struct `Institute.Application.Rule Tests` {
    @Test
    func `rule codes ci forwards its arguments as institute ci does`() throws {
        guard case .codes(.ci(let new)) = try rule(["codes", "ci", "--", "package", "plan", "--subject-repository", "rule-codes/buffer"]) else {
            Issue.record("rule codes ci parsed as another verb")
            return
        }
        guard case .ci(let old) = try institute(["ci", "--", "package", "plan", "--subject-repository", "rule-codes/buffer"]) else {
            Issue.record("institute ci parsed as another verb")
            return
        }
        #expect(Array(new.arguments.suffix(3)) == ["plan", "--subject-repository", "rule-codes/buffer"])
        #expect(new.arguments == old.arguments)
    }

    @Test
    func `rule codes lint takes what institute lint takes`() throws {
        guard case .codes(.lint(let new)) = try rule(["codes", "lint", "--fix"]) else {
            Issue.record("rule codes lint parsed as another verb")
            return
        }
        guard case .lint(let old) = try institute(["lint", "--fix"]) else {
            Issue.record("institute lint parsed as another verb")
            return
        }
        #expect(new.fix)
        #expect(old.fix)
    }

    @Test
    func `rule codes planner takes what institute planner takes`() throws {
        guard case .codes(.planner(.canary(let new))) = try rule(["codes", "planner", "canary", "--publish-run", "123"]) else {
            Issue.record("rule codes planner canary parsed as another verb")
            return
        }
        guard case .planner(.canary(let old)) = try institute(["planner", "canary", "--publish-run", "123"]) else {
            Issue.record("institute planner canary parsed as another verb")
            return
        }
        #expect(new.publication == "123")
        #expect(old.publication == "123")
    }

    @Test
    func `rule alone and rule codes alone name a subcommand instead of running one`() {
        #expect(throws: Command.Error.self) { _ = try rule([]) }
        #expect(throws: Command.Error.self) { _ = try rule(["codes"]) }
        #expect(throws: Command.Error.self) { _ = try rule(["ci"]) }
    }
}
