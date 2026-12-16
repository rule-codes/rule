import Rule

extension Rule.Sweep.Expectations {
    struct Hunk: Sendable, Hashable {
        var start: Swift.Int
        var removed: [Line]
        var added: [Line]
    }
}
