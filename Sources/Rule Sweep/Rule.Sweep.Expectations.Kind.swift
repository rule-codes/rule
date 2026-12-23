#if Command
    import Rule
    extension Rule.Sweep.Expectations {
        package enum Kind: Swift.String, Sendable, Hashable, CaseIterable {
            case expectation
            case test
            case loosened
            case value
            case disabled
            case known = "known issue"
            case tolerance
            case reference
        }
    }
#endif
