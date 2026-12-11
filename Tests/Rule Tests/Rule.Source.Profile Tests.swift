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
                (.rule, 174, "b1c3d5104137110bfb1f8ce0cafbfde03d60beaa96d9400d7727060e95e8d41c"),
                (.primitives, 176, "26c816febc0e83dc03b297a6f020d234428884a0a20ecf07f3ed8608d7097593"),
                (.standards, 171, "7d3ad658bff15620b1da56240b93ee803ab8cb65c568f3524144ba4fade4ea93"),
                (.product, 246, "6f9527e8d5288b8c30a6c209aa88e17663836a4651551c3629962961137fd840"),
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
