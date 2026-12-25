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
                    (.rule, 202, "4183769cf2f89ef87f260cdecc62dba37841ed41a2ede693a6b780d1268f52f8"),
                    (.product, 285, "9ab5deae2cdbe18aba582bca8ff49e832926f4879b112e8e1b3d1bbf144bf73c"),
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
