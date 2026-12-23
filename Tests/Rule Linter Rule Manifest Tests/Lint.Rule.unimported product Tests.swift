#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `unimported product Tests` {
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests`.Integration {
        @Test
        func `controls hold`() {
            let outcomes = Lint.Rule.`unimported product`.outcomes()
            #expect(outcomes.contains { $0.expected.count > 0 })
            for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
        }
    }
#endif
