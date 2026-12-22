import Rule

extension Rule.Application.Lint.Growth.Issue {
    package enum State: Swift.String, Sendable {
        case open
        case closed
        case unread
    }
}
