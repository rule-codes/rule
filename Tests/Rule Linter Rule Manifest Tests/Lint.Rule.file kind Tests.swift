#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `file kind Tests` {
            @Suite struct Unit {}
        }
    }

    extension `Lint.Rule Tests`.`file kind Tests`.Unit {
        @Test
        func `controls hold, and a server's or a host's release script is admitted`() {
            for outcome in Lint.Rule.`file kind`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
        }
    }
#endif
