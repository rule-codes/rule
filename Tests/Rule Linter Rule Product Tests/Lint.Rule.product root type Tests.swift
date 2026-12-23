#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Product
    import Testing

    @Suite
    struct `Lint.Rule.Product.Root.Type Tests` {
        @Suite struct Unit {}
    }

    extension `Lint.Rule.Product.Root.Type Tests`.Unit {
        @Test
        func `product root type controls hold`() {
            for outcome in Lint.Rule.`product root type`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
        }
    }
#endif
