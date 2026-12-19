import Lint
import Linter_Rule_Test_Support
import Testing

@testable import Rule_Linter_Rule_SQL

@Suite
struct `Lint.Rule.Fetch.Call Tests` {
    @Suite struct Unit {}
    @Suite struct Integration {}
}

extension `Lint.Rule.Fetch.Call Tests` {
    static func findings(_ source: Swift::String, file: Swift::String = "Sources/Controls Store/Store.swift") -> [Diagnostic.Record] {
        Lint.Rule.`fetch call`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
    }
}

extension `Lint.Rule.Fetch.Call Tests`.Unit {
    @Test(arguments: [
        "let rows = try connection.fetchAll(statement.query) { row in SQLite.Row(row) }",
        "let rows = try SQLite.Row.fetchAll(db, statement)",
        "let one = try Int.fetchOne(db, statement)",
        "let count = try Item.fetchCount(db)",
    ])
    func `a call of the call-level fetch fires`(source: Swift::String) {
        #expect(`Lint.Rule.Fetch.Call Tests`.findings(source).count == 1)
    }

    @Test(arguments: [
        "let rows = try statement.fetch.all(connection)",
        "let one = try statement.fetch.one(connection)",
        "func fetchAll(_ statement: Statement) {}",
        "let name = \"fetchAll\"",
    ])
    func `the fetch view, a declaration and a string do not fire`(source: Swift::String) {
        #expect(`Lint.Rule.Fetch.Call Tests`.findings(source).isEmpty)
    }

    @Test
    func `a test file is not checked`() {
        let source = "let rows = try connection.fetchAll(statement.query) { row in SQLite.Row(row) }"
        #expect(`Lint.Rule.Fetch.Call Tests`.findings(source, file: "Tests/Controls Tests/Store Tests.swift").isEmpty)
    }
}

extension `Lint.Rule.Fetch.Call Tests`.Integration {
    @Test
    func `controls hold`() {
        let outcomes = Lint.Rule.`fetch call`.outcomes()
        #expect(outcomes.contains { $0.expected.count > 0 })
        for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
    }
}
