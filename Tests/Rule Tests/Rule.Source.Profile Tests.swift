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
                    (.product, 285, "637ca474f7d8babe2096f70962d882a9f34ab43a9f29634cbf3be529d8b1f7ea"),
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
