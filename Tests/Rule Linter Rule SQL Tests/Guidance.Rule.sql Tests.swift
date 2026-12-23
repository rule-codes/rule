#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Definitions
    import Rule_Linter_Rule_SQL
    import Testing

    @Suite
    struct `Guidance.Rule.sql Tests` {
        static let detectors: [Lint.Rule] = [
            .`sql label`, .`sql string`, .`sql registry`(exceptions: .none), .`sql fragment`, .`sql edge`, .`store by hand`,
            .`grdb import`,
            .`fetch call`, .`unbounded fetch`, .`reduced fetch`, .`shaped returning`, .`query in loop`, .`fetched keys`,
            .`static condition`, .`offset page`, .`database closure type`, .`schema migration`, .`statement import`,
            .`test support sql`, .`write result`,
        ]

        @Test
        func `every rule that says it has a detector has one, and no other rule has`() {
            #expect(Guidance.Rule<Lint.Place>.sql.filter { $0.check.sees != nil }.map(\.id) == Self.detectors.map(\.id.underlying))
        }

        @Test(arguments: Guidance.Rule<Lint.Place>.sql)
        func `a rule states one sentence, and shows a breach and code that is none`(rule: Guidance.Rule<Lint.Place>) {
            #expect(rule.statement.hasSuffix(".") && !rule.statement.dropLast().contains(". "), "\(rule.id)")
            #expect(rule.examples.contains { if case .breach = $0.outcome { true } else { false } }, "\(rule.id)")
            #expect(rule.examples.contains { $0.outcome == .passes || $0.outcome == .outside }, "\(rule.id)")
        }

        @Test(arguments: detectors)
        func `the detector finds each breach, passes the rest and still misses what the rule says it misses`(rule: Lint.Rule) {
            for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
        }
    }
#endif
