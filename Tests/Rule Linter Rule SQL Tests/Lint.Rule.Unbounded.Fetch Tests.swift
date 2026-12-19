import Lint
import Linter_Rule_Test_Support
import Testing

@testable import Rule_Linter_Rule_SQL

@Suite
struct `Lint.Rule.Unbounded.Fetch Tests` {
    @Suite struct Unit {}
    @Suite struct Integration {}
}

extension `Lint.Rule.Unbounded.Fetch Tests` {
    static func findings(_ source: Swift::String, file: Swift::String = "Sources/Controls Store/Store.swift") -> [Diagnostic.Record] {
        Lint.Rule.`unbounded fetch`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
    }
}

extension `Lint.Rule.Unbounded.Fetch Tests`.Unit {
    @Test(arguments: [
        "let rows = try Item.fetch.all(db)",
        "let rows = try Item.where(\\.isOpen).order(by: \\.id).fetch.all(db)",
        "let rows = try statement.fetch.all(connection)",
        "let rows = try Item.statement(of: run).fetch.all(connection).map(Row.init)",
    ])
    func `a fetch all without a limit is found`(source: Swift::String) {
        #expect(`Lint.Rule.Unbounded.Fetch Tests`.findings(source).count == 1)
    }

    @Test(arguments: [
        "let rows = try Item.limit(10).fetch.all(db)",
        "let rows = try Item.where(\\.isOpen).limit(10, offset: 20).order(by: \\.id).fetch.all(db)",
        "let rows = try Item.order(by: \\.id).limit(page.size).fetch.all(db)",
        "let kinds = try Kind.order(by: \\.id).fetch.all(db, maximum: 16)",
        "let changed = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db)",
        "let one = try Item.fetch.one(db)",
        "let count = try Item.fetch.count(db)",
        "let all = items.all",
    ])
    func `a fetch all after a limit, and other reads, are clean`(source: Swift::String) {
        #expect(`Lint.Rule.Unbounded.Fetch Tests`.findings(source).isEmpty)
    }

    @Test
    func `a test file is not read`() {
        let source = "let rows = try Item.fetch.all(db)"
        #expect(`Lint.Rule.Unbounded.Fetch Tests`.findings(source, file: "Tests/Controls Tests/Store Tests.swift").isEmpty)
    }
}

extension `Lint.Rule.Unbounded.Fetch Tests`.Integration {
    @Test
    func `controls hold`() {
        let outcomes = Lint.Rule.`unbounded fetch`.outcomes()
        #expect(outcomes.contains { $0.expected.count > 0 })
        for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
    }
}
