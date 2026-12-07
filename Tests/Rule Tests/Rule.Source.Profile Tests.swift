import Rule_Model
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
                (.rule, 168, "570b3406b65e2f8f28eeef7b2c2dbbd61771bcbe426c77b04f111886957f9da3"),
                (.primitives, 171, "b55b71bede6ce3acee4400191c3af22fbd1fefd19c0fbd69e39d6e07ca3dcb0e"),
                (.standards, 164, "614ef9f7d1428d9161c396e5447c8c82a5370197de2faebe1073a69ef9fd5773"),
                (.product, 179, "8a599073852e8f16a7bffb0ac335226b67e30160fe8a1a1f79e7b3efcd88e0aa"),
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
