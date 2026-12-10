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
                (.rule, 175, "464d5e2f44c9b777b8c007a9f4cb225a388dc6ff96b26b1a0f4deec64e6e0daa"),
                (.primitives, 178, "e90d9f699d500978433f6ab22730d4db239c80cbc971a65d1f7642163b554b34"),
                (.standards, 172, "0840bff1750c7c7b839cb0c407a5f58868d5fa3ec01a5ad54fd3956c8949d31f"),
                (.product, 247, "74b8c9dbfb20a7ef1209ba9c9fd4e8b55f72657e5ac49ecb24732179134b3c8e"),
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
