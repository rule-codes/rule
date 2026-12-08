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
                (.rule, 168, "843ef58bd3ae99ede518fdbfdfc0b665f2673929ea37faa1e5f8ccd44953ddff"),
                (.primitives, 171, "345edaa055e6050c39a129e3d13b373a45dfe3a6b7dcc40a29c89273cb53d5fa"),
                (.standards, 164, "a5cea9383a07d932b6a3038564ec330f76fb82ca13d22baff74bd776f69389ff"),
                (.product, 212, "41c49aab8a56ef15175df032a7a4fd46eac62b9787228cabb4f25c5eb87a6bad"),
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
