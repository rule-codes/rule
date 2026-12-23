#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Architecture

    extension `Lint.Rule Tests` {
        @Suite struct `concept Tests` {
            @Test func `raw concept's controls hold`() {
                for outcome in Lint.Rule.`raw concept`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }

            @Test func `concept parallel's controls hold`() {
                for outcome in Lint.Rule.`concept parallel`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }
#endif
