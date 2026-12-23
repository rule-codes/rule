#if Command
    import Git
    import Rule
    import Rule_Source_Policy
    import Rule_Source_Profile
    import Source_Profile
    import Testing

    extension Rule.Source.Bundle {
        @Suite
        struct Test {
            @Test
            func `the rules of each bundle keep their published count and profile`() {
                let policy = Rule.Source.Policy.current
                let expected: [(Rule.Source.Bundle, Swift.Int, Swift.String)] = [
                    (.rule, 202, "8f97f97964c9fb3c4fbe78670394c88a37b93ae9c5a5a97e77f729f20f5baf8e"),
                    (.product, 284, "0c5a09f8e8b23b4b89f42de98e9aa739a1ca065b2f451e9202619080e242ac51"),
                ]
                for (bundle, count, digest) in expected {
                    let rules = bundle.rules
                    #expect(rules.count == count, "\(bundle): \(rules.count)")
                    #expect(Set(rules).count == count)
                    #expect(rules.map(\.token) == rules.map(\.token).sorted())
                    #expect(
                        policy.linter(bundle: bundle, rules: rules).digest == .init(digest),
                        "\(bundle): \(policy.linter(bundle: bundle, rules: rules).digest)"
                    )
                }
            }
        }
    }
#endif
