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
                (.rule, 168, "cca1bbb7c0e632f838593e9df318f53879f5eed533ba372cc2ac08826827287f"),
                (.primitives, 171, "a2096a8eb19019a816daf691f03eb01ecbacb16290fac81db539bca868c14935"),
                (.standards, 164, "187439f191554e5b91c9ff47e6491fe16980e4493760d03de2ba49044eccae2c"),
                (.product, 219, "f00283a8d06cde8a1249735a70364a956ac76c10b7362dd16c1c1ce499bdd12f"),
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
