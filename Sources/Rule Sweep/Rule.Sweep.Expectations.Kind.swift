import Rule
extension Rule.Sweep.Expectations {
    package enum Kind: Swift.String, Sendable, Hashable, CaseIterable {
        case expectation
        case test
        case suite
        case disabled
        case known = "known issue"
        case tolerance
        case reference
    }
}

extension Rule.Sweep.Expectations.Kind {

    static let removals: [Self] = [.expectation, .test, .suite]

    static let additions: [Self] = [.disabled, .known]
}
