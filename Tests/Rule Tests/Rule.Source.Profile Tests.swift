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
            (.rule, 158, "06feeb887d225ec206f7e6783673c31bb9e7e1ede1cd0fb1db70725356252d07"),
            (.primitives, 161, "772dc034a3de5edbd78838225554373b4c130e301606ed28d76f3a210a67e627"),
            (.standards, 154, "15aadabb5ec7d53d8651e80bbb81826666e2617a85ca4630c810d67ee48ebd08"),
            (.product, 169, "c3abe035c759109227d6049aaa87875c77aa8e1c299542d003b1e1370299b7d6"),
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
