import Lint
import Linter_Rule
import Linter_Rule_Rules
import Linter_Rule_Test_Support
import SwiftParser
import Testing

@testable import Linter_Product_Rules

/// Every rule the product rule set declares, by id; a rule added to the set is added here in the same change.
private let productRuleIDs: Swift::Set<Swift::String> = [
    "heavy dependency",
    "core import",
    "nested package",
    "client contract",
    "word outside words",
    "ambient input",
    "layer import",
    "main actor in root",
    "product isolation",
    "notification center",
    "markup as text",
]

extension Lint.Rule.Bundle {
    @Suite
    struct Test {
        @Suite struct Unit {}
    }
}

extension Lint.Rule.Bundle.Test.Unit {
    @Test
    func `the bundle is the rule bundle without its library rules, and every product rule`() {
        let universal = Swift::Set(Lint.Rule.Bundle.rule.map(\.rule.id.underlying))
        let enabled = Lint.Rule.Bundle.product.filter { $0.mode == .enabled }.map(\.rule.id.underlying)
        #expect(Swift::Set(enabled).subtracting(universal) == productRuleIDs)
        #expect(Lint.Rule.Bundle.library.isSubset(of: universal))
        #expect(Lint.Rule.Bundle.library.count == 5)
        #expect(Swift::Set(Lint.Rule.Bundle.product.map(\.rule.id.underlying)).isDisjoint(with: Lint.Rule.Bundle.library))
        let kept = Swift::Set(Lint.Rule.Bundle.rule.filter { $0.mode == .enabled }.map(\.rule.id.underlying)).subtracting(Lint.Rule.Bundle.library)
        #expect(kept.isSubset(of: Swift::Set(enabled)))
        #expect(enabled.count == Swift::Set(enabled).count)
        #expect(productRuleIDs.isDisjoint(with: universal))
    }

    @Test
    func `every control yields the applicability and findings it declares`() {
        for entry in Lint.Rule.Bundle.product where productRuleIDs.contains(entry.rule.id.underlying) {
            for control in entry.rule.controls {
                let observation = entry.rule.observe(
                    Lint.Source.parsed(
                        from: control.source,
                        file: control.path.underlying,
                        types: Lint.Brand.types(in: Parser.parse(source: control.source)),
                        index: control.index(tree: Parser.parse(source: control.source), parse: { Parser.parse(source: $0) })
                    ),
                    .warning
                )
                #expect(
                    observation.applicability == control.applicability,
                    "\(entry.rule.id.underlying): \(control.id.underlying)"
                )
                if control.applicability == .applicable {
                    #expect(
                        observation.findings.count == control.expectation.count,
                        "\(entry.rule.id.underlying): \(control.id.underlying) gives \(observation.findings.count)"
                    )
                }
            }
        }
    }
}
