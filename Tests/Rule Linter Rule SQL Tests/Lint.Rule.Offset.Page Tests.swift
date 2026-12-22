import Lint
import Lint_Rule_Test_Support
import Testing

@testable import Rule_Linter_Rule_SQL

@Suite
struct `Lint.Rule.Offset.Page Tests` {
    @Suite struct Unit {}
    @Suite struct Integration {}
}

extension `Lint.Rule.Offset.Page Tests` {
    static func findings(_ source: Swift::String) -> [Diagnostic.Record] {
        Lint.Rule.`offset page`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name("Sources/Controls Store/Store.swift")), .warning).findings
    }
}

extension `Lint.Rule.Offset.Page Tests`.Unit {
    @Test(arguments: [
        "let page = newest.limit(input.limit).offset(input.skip).select { $0.id }",
        "let page = try Item.all.ordered().limit(Int(clamping: limit)).offset(Int(clamping: after)).fetch.all(db)",
        "let page = Item.offset(skip).limit(50)",
        "let page = Item.offset(skip).order { $0.id }.limit(size)",
    ])
    func `FOUNDOffset.Page`(source: Swift::String) {
        #expect(`Lint.Rule.Offset.Page Tests`.findings(source).count == 1)
    }

    @Test(arguments: [
        "let slug = Item.all.newest().limit(1).offset(place).select { $0.slug }",
        "let rest = Item.all.limit(5).offset(1)",
        "let page = Item.where { $0.id > last }.order { $0.id }.limit(limit + 1)",
        "let view = Text(title).offset(y: height)",
        "let view = Text(title).offset(drag)",
        "let index = text.index(text.startIndex, offsetBy: n)",
    ])
    func `CLEANOffset.Page`(source: Swift::String) {
        #expect(`Lint.Rule.Offset.Page Tests`.findings(source).isEmpty)
    }
}

extension `Lint.Rule.Offset.Page Tests`.Integration {
    @Test
    func `controls hold`() {
        let outcomes = Lint.Rule.`offset page`.outcomes()
        #expect(outcomes.contains { $0.expected.count > 0 })
        for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
    }
}
