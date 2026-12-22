import Lint
import Lint_Rule_Test_Support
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
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).filter { $0 > 1 }",
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).prefix(2)",
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).suffix(2)",
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).dropLast(2)",
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).dropFirst(2)",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); _ = rows.filter { $0 > 1 } }",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); _ = Swift.Dictionary(grouping: rows, by: \\.self) }",
        "func f() throws { let rows = try Refusal.database { () throws in try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db) }; _ = rows.filter { $0 > 1 } }",
        "func f() throws { _ = Swift.Dictionary(grouping: try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db), by: \\.self) }",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); for row in rows where row > 1 { print(row) } }",
    ])
    func `FOUNDShaped.Returning`(source: Swift::String) {
        #expect(`Lint.Rule.Shaped.Returning Tests`.findings(source).count == 1)
    }

    @Test(arguments: [
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).sorted().prefix(2)",
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).sorted().reversed().prefix(2)",
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).map(\\.self).sorted { $0 > $1 }.filter { $0 > 1 }",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); _ = rows.sorted().suffix(2) }",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); let ordered = rows.sorted(); _ = ordered.prefix(2) }",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).sorted(); _ = rows.dropFirst(2) }",
        "func f() throws { var rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); rows.sort(); _ = rows.prefix(2) }",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); for row in rows.sorted() where row > 1 { print(row) } }",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); _ = Dictionary(grouping: rows.sorted(), by: \\.self) }",
        "func f() throws { _ = Dictionary(grouping: try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).sorted(), by: \\.self) }",
    ])
    func `a sort hides no finding that comes after it`(source: Swift::String) {
        #expect(`Lint.Rule.Shaped.Returning Tests`.findings(source).count == 1)
    }

    @Test(arguments: [
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).sorted()",
        "let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db).sorted { $0 > $1 }.map(\\.self)",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); return rows.sorted() }",
        "func f() throws { var rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); rows.sort(); return rows }",
        "func f() throws { let rows = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); for row in rows.sorted() { print(row) } }",
        "func f() throws { let rows = try Refusal.database { () throws in try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db) }; _ = rows.sorted() }",
    ])
    func `rows of returning have no order, so sorting them in Swift is clean`(source: Swift::String) {
        #expect(`Lint.Rule.Shaped.Returning Tests`.findings(source).isEmpty)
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
