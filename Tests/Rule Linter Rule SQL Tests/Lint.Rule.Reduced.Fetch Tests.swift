import Lint
import Linter_Rule_Test_Support
import Testing

@testable import Rule_Linter_Rule_SQL

@Suite
struct `Lint.Rule.Reduced.Fetch Tests` {
    @Suite struct Unit {}
    @Suite struct Integration {}
}

extension `Lint.Rule.Reduced.Fetch Tests` {
    static func findings(_ source: Swift::String, file: Swift::String = "Sources/Controls Store/Store.swift") -> [Diagnostic.Record] {
        Lint.Rule.`reduced fetch`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
    }
}

extension `Lint.Rule.Reduced.Fetch Tests`.Unit {
    @Test(arguments: [
        "let open = try Item.fetch.all(db).filter { $0.isOpen }",
        "let n = try Item.limit(5).fetch.all(db).count",
        "let ids = try Item.fetch.all(db).map(\\.id).sorted()",
        "let first = try (Item.fetch.all(db)).first",
        "func f() throws { let rows = try Item.fetch.all(db); return rows.max { $0.at < $1.at } }",
        "func f() throws { let rows = try Item.fetch.all(db); for row in rows where row.isOpen { print(row) } }",
        "func f() throws { let rows = try Item.fetch.all(db); _ = Dictionary(grouping: rows, by: \\.kind) }",
        "func f() throws { let rows = try Item.fetch.all(db); _ = Swift.Dictionary(grouping: rows, by: \\.kind) }",
        "func f() throws { let rows = try Item.fetch.all(db); let ids = rows.map(\\.id); _ = rows.filter { $0.isOpen } }",
        "func all() throws -> [Item] { try Item.fetch.all(db, maximum: 9) }\nfunc f() throws { _ = try all().filter { $0.isOpen } }",
        "func all() throws -> [Item] { return try Item.fetch.all(db, maximum: 9).map { $0 } }\nfunc f() throws { let rows = try all(); _ = rows.max { $0.at < $1.at } }",
        "func f() throws { let rows = try Item.fetch.all(db); let g = Dictionary(grouping: rows, by: \\.kind); _ = g[.open] }",
        "func f() throws { let rows = try Item.fetch.all(db); let g = Dictionary(grouping: rows, by: \\.parent); _ = parents.map { g[$0.id] }; _ = g.count }",
        "func f() throws { let rows = try Item.fetch.all(db); let g = Dictionary(grouping: rows) { $0.parent }; _ = parents.map { g[$0.id] } }",
    ])
    func `FOUNDReduced.Fetch`(source: Swift::String) {
        #expect(`Lint.Rule.Reduced.Fetch Tests`.findings(source).count == 1)
    }

    @Test(arguments: [
        "func all() throws -> [Item] { try Item.fetch.all(db, maximum: 9) }\nfunc f() throws { _ = try all().map(Row.init) }",
        "let rows = try Item.where { $0.isOpen }.limit(5).fetch.all(db)",
        "let rows = try Item.fetch.all(db).map(Row.init)",
        "func f() throws -> [Row] { let rows = try Item.fetch.all(db); return rows.map(Row.init) }",
        "let n = try Item.fetch.count(db)",
        "func f() throws { let rows = try Item.fetch.all(db); let other = [1]; _ = other.count; print(rows) }",
        "func f() throws { let rows = try Item.fetch.all(db); print(rows.count); for row in rows { print(row) } }",
        "func f() throws { let changed = try Item.update { $0.x = 1 }.returning(\\.id).fetch.all(db); print(changed.count) }",
        "func f() throws { let rows = try Item.fetch.all(db); let g = Swift.Dictionary(grouping: rows, by: \\.parent); _ = parents.map { Row($0, items: g[$0.id] ?? []) } }",
        "func f() throws { let rows = try Item.fetch.all(db); let g = Dictionary(grouping: rows, by: \\.parent); _ = parents.map { parent in g[parent.id, default: []] } }",
    ])
    func `CLEANReduced.Fetch`(source: Swift::String) {
        #expect(`Lint.Rule.Reduced.Fetch Tests`.findings(source).isEmpty)
    }
}

extension `Lint.Rule.Reduced.Fetch Tests`.Integration {
    @Test
    func `controls hold`() {
        let outcomes = Lint.Rule.`reduced fetch`.outcomes()
        #expect(outcomes.contains { $0.expected.count > 0 })
        for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
    }
}
