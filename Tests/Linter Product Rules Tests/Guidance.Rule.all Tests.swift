import Lint
import Lint_Rule
import Lint_Rule_Test_Support
import Linter_Product_Rules
import Linter_Rule_Rules
import Rule_Definitions
import Testing

@Suite
struct `Guidance.Rule.all Tests` {
    static let detectors: [Lint.Rule] = {
        var seen: Swift::Set<Lint.Rule.ID> = []
        return (Lint.Rule.Bundle.product + Lint.Rule.Bundle.rule).map(\.rule).filter { $0.definition != nil && seen.insert($0.id).inserted }
    }()

    @Test
    func `every rule that says it has a detector has one, and no other rule has`() {
        let stated = Guidance.Rule<Lint.Place>.all.filter { $0.check.sees != nil }.map(\.id)
        #expect(stated.sorted() == Self.detectors.map(\.id.underlying).sorted())
        #expect(Swift::Set(stated).count == stated.count)
    }

    @Test(arguments: Guidance.Rule<Lint.Place>.all)
    func `a rule states one sentence, and shows a breach and code that is none`(rule: Guidance.Rule<Lint.Place>) {
        #expect(rule.statement.hasSuffix(".") && !rule.statement.dropLast().contains(". "), "\(rule.id)")
        #expect(rule.examples.contains { if case .breach = $0.outcome { true } else { false } }, "\(rule.id)")
        #expect(rule.examples.contains { $0.outcome == .passes || $0.outcome == .outside }, "\(rule.id)")
        #expect(rule.examples.allSatisfy { !$0.name.isEmpty } && Swift::Set(rule.examples.map(\.name)).count == rule.examples.count, "\(rule.id)")
    }

    @Test(arguments: detectors)
    func `the detector finds each breach, passes the rest and still misses what the rule says it misses`(rule: Lint.Rule) {
        for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
    }
}
