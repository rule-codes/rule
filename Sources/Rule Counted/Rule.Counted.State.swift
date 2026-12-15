internal import Rule

extension Rule.Counted {
    package enum State: Swift.String, Sendable, Hashable {
        case green
        case red
        case excepted
        case notrun
    }
}

extension Rule.Counted.State {
    package init(counted: Swift.Int, over: Swift.Int, hand: Swift.Int, failed: Swift.Int, absent: Swift.Int) {
        self =
            if over > 0 || hand > 0 {
                .red
            } else if failed > 0 {
                .notrun
            } else if counted > 0 {
                .green
            } else if absent > 0 {
                .excepted
            } else {
                .red
            }
    }
}

extension Rule.Counted.State: Swift.CustomStringConvertible {
    package var description: Swift.String { rawValue }
}
