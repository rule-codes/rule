import Lint
import Linter_Rule_Test_Support
import Testing

@testable import Rule_Linter_Rule_SQL

@Suite
struct `Lint.Rule.Shaped.Returning Tests` {
    @Suite struct Unit {}
    @Suite struct Integration {}
}

extension `Lint.Rule.Shaped.Returning Tests` {
    static func findings(_ source: Swift::String) -> [Diagnostic.Record] {
        Lint.Rule.`shaped returning`.observe(
            Lint.Source.parsed(from: source, file: Lint.Source.Name("Sources/Controls Store/Store.swift")),
            .warning
        ).findings
    }
}

extension `Lint.Rule.Shaped.Returning Tests`.Unit {
    @Test(arguments: [
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).sorted()",
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).dropFirst(2)",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); _ = rows.filter { $0 > 1 } }",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); _ = Swift.Dictionary(grouping: rows, by: \\.self) }",
        "func f() throws { let rows = try Refusal.database { () throws in try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db) }; _ = rows.sorted() }",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); for row in rows where row > 1 { print(row) } }",
    ])
    func `FOUNDShaped.Returning`(source: Swift::String) {
        #expect(`Lint.Rule.Shaped.Returning Tests`.findings(source).count == 1)
    }

    @Test(arguments: [
        "let rows = try Item.fetch.all(db).sorted()",
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).map(\\.self)",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); print(rows.count) }",
    ])
    func `CLEANShaped.Returning`(source: Swift::String) {
        #expect(`Lint.Rule.Shaped.Returning Tests`.findings(source).isEmpty)
    }
}

extension `Lint.Rule.Shaped.Returning Tests`.Integration {
    @Test
    func `controls hold`() {
        let outcomes = Lint.Rule.`shaped returning`.outcomes()
        #expect(outcomes.contains { $0.expected.count > 0 })
        for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
    }
}
