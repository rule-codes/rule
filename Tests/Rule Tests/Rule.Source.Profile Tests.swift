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
                (.rule, 168, "d2499bbe599d663534e491071c0e632977cbd0dce36ad79f8ebbe40508e0aff9"),
                (.primitives, 171, "d56408dbaa2cb916ba423d658e741eabec5161c4486147ad07a01e62c715c56e"),
                (.standards, 164, "735df9647ed90417939a56e3a21ba070a2409fa33d060d1003c9cc2ca9f4adf3"),
                (.product, 212, "6a3a12a25004f2e09a8ecd1fada93a890931462146a177dafd7298be4d956bb6"),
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
