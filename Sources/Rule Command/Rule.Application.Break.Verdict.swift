#if Command
    import Rule
    import Rule_Limits

    extension Rule.Application.Break {
        enum Verdict: Hashable {
            case unnoticed
            case noticed
            case stopped
        }
    }

    extension Rule.Application.Break.Verdict {
        init(code: Swift.Int) {
            switch code {
            case 0, Swift.Int(Rule::Rule.Limits.untested): self = .unnoticed
            case 124, 137, 152: self = .stopped
            default: self = .noticed
            }
        }
    }
#endif
