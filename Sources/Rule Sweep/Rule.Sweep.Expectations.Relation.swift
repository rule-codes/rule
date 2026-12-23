#if Command
    import Rule

    extension Rule.Sweep.Expectations {
        enum Relation: Sendable, Hashable {
            case equal
            case truth
            case near
            case part
            case bound
            case present
            case error
            case failure
            case anything
            case argument
            case other
        }
    }

    extension Rule.Sweep.Expectations.Relation {
        var strength: Swift.Int {
            switch self {
            case .equal, .truth, .error, .argument, .other: 3
            case .near, .failure: 2
            case .part, .bound, .present, .anything: 1
            }
        }
    }
#endif
