import Rule_Model
import Rule_Source_Policy
import Rule_Source_Profile
import Source_Profile
import Testing

@Suite
struct `Rule source profile` {
    @Test
    func `the rules of each bundle keep their published count and profile`() {
        let policy = Rule.Source.Policy.current
        let expected: [(Rule.Source.Bundle, Swift.Int, Swift.String)] = [
            (.rule, 167, "8f1b338e26942e7c79c6f9ac9f4c9e0e56f7de9e44782cf7ca4064d081665749"),
            (.primitives, 170, "ed3e089893eb578f525f5069d62a410ed72d5629b4f5a4f3b2215b6ae305adad"),
            (.standards, 163, "9c73e8ca4fd335181d7aab899e1225d8c6405e8a4458fba78a9b2f89c289374c"),
            (.product, 178, "77292fa3bbf844b3a545d36eaddee3d6471dc20129fdd01cb11ec2adbed73a45"),
        ]
        for (bundle, count, digest) in expected {
            let rules = Rule.Source.Profile(policy: policy).rules(for: bundle)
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
