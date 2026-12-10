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
                (.rule, 167, "eb8cdd1a70e669a2de75d5d0481e8caf355d8bfea888ab5501b33978f9536d89"),
                (.primitives, 170, "254409fde27d97b8d6138d989541cab55e773772f6f845492e4266a5631195fb"),
                (.standards, 163, "0cb2d46a3c7748bc4750dd157117381f4a5f9eb2f180877dc3535a6b4dad7a08"),
                (.product, 212, "d43195cbaea7736833a89115f41c7adbaf09c4831f9799ea8fd776d6a2dea9c9"),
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
