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
            (.rule, 159, "add539b845767f827c16d35d3cfca3dea77071a7f784481253e890d522a7a59c"),
            (.primitives, 162, "c5f7732e6cc181720ba6494adae40b33970e39fb029b9aa9b32af2c33c613b08"),
            (.standards, 155, "a2cab66ead2fb5890c91ca8b4d6c91c54840b19f5c00c99b2d790cb8cf924df0"),
            (.product, 170, "ad2fbb22066b936f8cf750909568f3f8fd7878b9d9e4c487e6e2e4d7bd385702"),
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
