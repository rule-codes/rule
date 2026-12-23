#if Command
    import Rule

    extension Rule.Application.Lint.Growth.Issue {
        package enum State: Swift.String, Sendable {
            case open
            case closed
            case unread
        }
    }

    extension Rule.Application.Lint.Growth.Issue.State {
        func standing(closed: Swift.Int?, at seconds: Swift.Int) -> Self {
            guard self == .closed, let closed, closed > seconds else { return self }
            return .open
        }
    }
#endif
