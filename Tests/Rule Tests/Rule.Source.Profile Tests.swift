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
                (.rule, 169, "ba97b5d6a6b75cda88f74ccff68df2faa5c92dcd2ca0fc4056304d5ff2cc10b7"),
                (.primitives, 172, "b2958161011095ca1cc46ce33c2bda7ee52f43c1fc62974284491636ceea2209"),
                (.standards, 165, "e20cd92d8b106e133d40f9be8195f2e253ff62a215ded06e1e460b6a918943a1"),
                (.product, 213, "a28b76081b828b8bfcdaf53e1b1b9c2cd896c7411e95061380181fcef0cc8063"),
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
