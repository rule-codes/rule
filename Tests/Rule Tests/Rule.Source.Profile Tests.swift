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
                (.rule, 172, "7a9dfdb53e2cbd3406a3977cedca9292428bef9884a721e7c20fd757d7be892d"),
                (.primitives, 175, "e48652d2cbf0aad0d7b5cff5bb29e32b095532e473c9ef97f708a51c13b3d5d7"),
                (.standards, 169, "98a26ad8d61a3d317b8ea59d492b9b96997df0954cb8f64aa1742627bf290232"),
                (.product, 244, "475a2b313b56022d76148cb69e884bf859f6956b79babd671d920155c744dcaa"),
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
