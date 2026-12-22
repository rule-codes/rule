import Lint
import Lint_Rule_Test_Support
import Testing

@testable import Rule_Linter_Rule_SQL

@Suite
struct `Lint.Rule.Static.Condition Tests` {
    @Suite struct Unit {}
    @Suite struct Integration {}
}

extension `Lint.Rule.Static.Condition Tests` {
    static func findings(_ source: Swift::String) -> [Diagnostic.Record] {
        Lint.Rule.`static condition`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name("Sources/Controls SQL/Item.swift")), .warning).findings
    }
}

extension `Lint.Rule.Static.Condition Tests`.Unit {
    @Test(arguments: [
        "extension Item { static func of(_ owner: Int) -> SQL.Where<Self> { Self.where { $0.owner.eq(owner) } } }",
        "extension Shop.Item { package static func of(_ owner: Int) -> SQL.Where<Shop.Item> { Self.all } }",
        "@Table struct Item { static func named(_ name: String, at moment: Int) -> SQL.Where<Item> { Self.all } }",
    ])
    func `FOUNDStatic.Condition`(source: Swift::String) {
        #expect(`Lint.Rule.Static.Condition Tests`.findings(source).count == 1)
    }

    @Test(arguments: [
        "extension Item { static func open() -> SQL.Where<Self> { Self.where { $0.open } } }",
        "extension Item { static var open: SQL.Where<Self> { Self.where { $0.open } } }",
        "extension SQL.Where where From == Item { func of(_ owner: Int) -> Self { self.where { $0.owner.eq(owner) } } }",
        "extension Item.TableColumns { func latest(at m: Int) -> SQL.Where<Item> { Item.where { $0.at <= m } } }",
        "extension Library.Column { static func row(_ name: String, of letters: Letters) -> SQL.Where<Letter.Field> { Letter.Field.all } }",
        "extension Item { static func newest(_ kind: Kind) -> some SQL.SelectStatementOf<Self> { Self.order { $0.at.desc() } } }",
    ])
    func `CLEANStatic.Condition`(source: Swift::String) {
        #expect(`Lint.Rule.Static.Condition Tests`.findings(source).isEmpty)
    }
}

extension `Lint.Rule.Static.Condition Tests`.Integration {
    @Test
    func `controls hold`() {
        let outcomes = Lint.Rule.`static condition`.outcomes()
        #expect(outcomes.contains { $0.expected.count > 0 })
        for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
    }
}
