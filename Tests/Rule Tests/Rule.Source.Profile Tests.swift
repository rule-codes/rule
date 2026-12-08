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
                (.rule, 167, "a9d399a7d7f0ecd34f9a7a14a8fe6df7ad1b5cdf944b64df03318768fbbc8b83"),
                (.primitives, 170, "696726aca079f4adbac3cd78c0495fcc0cbeb6541d3c5730443f023b68fd1579"),
                (.standards, 163, "f43d4d41fba7b907e33e228f09745672795efd141340965f26e6b8c5acd26d3d"),
                (.product, 211, "b5017cbefeb13a483c2a94ca834c155c8858162ecfe205a319c580d4bbe05409"),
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
