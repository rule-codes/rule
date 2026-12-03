import Lint
import Linter_Institute_Rules
import Linter_Rules
import Linter_Rules_Test_Support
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

@Suite
struct `Lint Rule Bundle product Tests` {
    @Suite struct Composition {}
}

extension `Lint Rule Bundle product Tests`.Composition {
    @Test
    func `the bundle is the institute bundle and every product rule`() {
        let universal = Swift::Set(Lint.Rule.Bundle.institute.map(\.rule.id.underlying))
        let enabled = Lint.Rule.Bundle.product.filter { $0.mode == .enabled }.map(\.rule.id.underlying)
        #expect(Swift::Set(enabled).subtracting(universal) == productRuleIDs)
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
