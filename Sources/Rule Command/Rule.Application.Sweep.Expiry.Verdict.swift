#if Command
    import Rule

    extension Rule.Application.Sweep.Expiry {
        package enum Verdict: Equatable, Sendable {
            case valid(left: Swift.Int)
            case expiring(left: Swift.Int)
            case expired
        }
    }
#endif
