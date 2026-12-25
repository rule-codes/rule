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
                    (.rule, 201, "c82efdf668cf7319d0d9b8673c2b4370e3c72eb6500c7fdff6a8aac9dbadafb2"),
                    (.product, 284, "ec78f0b59414d260422944fb224059db29cfe30fb590607a6a90b388e921ca68"),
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
