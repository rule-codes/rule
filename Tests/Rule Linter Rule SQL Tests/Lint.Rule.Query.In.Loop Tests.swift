import Lint
import Lint_Rule_Test_Support
import Testing

@testable import Rule_Linter_Rule_SQL

@Suite
struct `Lint.Rule.Query.In.Loop Tests` {
    @Suite struct Unit {}
    @Suite struct Integration {}
}

extension `Lint.Rule.Query.In.Loop Tests` {
    static func findings(_ source: Swift::String, file: Swift::String = "Sources/Controls Store/Store.swift") -> [Diagnostic.Record] {
        Lint.Rule.`query in loop`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
    }
}

extension `Lint.Rule.Query.In.Loop Tests`.Unit {
    @Test(arguments: [
        "func f() throws { for id in ids { _ = try Item.where { $0.id.eq(id) }.fetch.one(db) } }",
        "func f() throws { try ids.forEach { id in try Item.where { $0.id.eq(id) }.delete().execute(db) } }",
        "func f() throws -> [Int] { try sweeps.map { try Result.where { $0.sweep.eq($0.id) }.fetch.count(db) } }",
        "func f() throws { while let id = next() { _ = try connection.fetchAll(statement(id)) { $0 } } }",
        "func f() throws { for row in ended { try Dispatch.revised(row).execute(db) } }",
        "func f() throws { for record in batch.records { try Version.capture(record).execute(db) } }",
        "func f() throws { for item in items { try item.insertion.execute(db) } }",
        "func load(_ id: Int) throws -> Item? { try Item.where { $0.id.eq(id) }.fetch.one(db) }\nfunc f() throws { for id in ids { _ = try load(id) } }",
        "func load(_ id: Int, kind: Kind = .a) throws -> Item? { try Item.where { $0.id.eq(id) }.fetch.one(db) }\nfunc f() throws { _ = try ids.map { try store.load($0) } }",
    ])
    func `FOUNDQuery.In.Loop`(source: Swift::String) {
        #expect(`Lint.Rule.Query.In.Loop Tests`.findings(source).count == 1)
    }

    @Test(arguments: [
        "func f() throws { for item in try Item.limit(5).fetch.all(db) { print(item) } }",
        "func f() throws { try items.forEach(maximum: SQL.Batch.maximum) { try Item.insert { $0 }.execute(db) } }",
        "func f() throws { let rows = try Item.limit(5).fetch.all(db); for row in rows { print(row) } }",
        "func f() { for task in tasks { task.execute() } }",
        "func f() throws { for statement in Schema.statements { _ = try connection.execute(statement.query) } }",
        "func load(_ id: Int) throws -> Item? { try Item.where { $0.id.eq(id) }.fetch.one(db) }\nfunc f() throws { _ = try load(1) }",
        "func load(_ id: Int) throws -> Item? { try Item.where { $0.id.eq(id) }.fetch.one(db) }\nfunc f() throws { for id in ids { _ = try load(by: id) } }",
        "func f() throws { for batch in Store.batches(records) { try Item.keeping(batch).execute(db) } }",
        "func f() throws { for kind in Kind.allCases { _ = try Item.of(kind).fetch.count(db) } }",
        "func f(_ ids: [Int]?) throws { _ = try ids.map { try Item.of($0).fetch.all(db) } ?? Item.all.fetch.all(db) }",
    ])
    func `CLEANQuery.In.Loop`(source: Swift::String) {
        #expect(`Lint.Rule.Query.In.Loop Tests`.findings(source).isEmpty)
    }
}

extension `Lint.Rule.Query.In.Loop Tests`.Integration {
    @Test
    func `controls hold`() {
        let outcomes = Lint.Rule.`query in loop`.outcomes()
        #expect(outcomes.contains { $0.expected.count > 0 })
        for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
    }
}
