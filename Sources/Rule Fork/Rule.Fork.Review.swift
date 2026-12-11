public import Rule

extension Rule.Fork {
    public struct Review<Gap: Swift.Sendable & Swift.Hashable>: Swift.Sendable, Swift.Hashable {
        public var accepted: [Gap]
        public var unlisted: [Gap]
        public var stale: [Difference]

        public init(accepted: [Gap] = [], unlisted: [Gap] = [], stale: [Difference] = []) {
            self.accepted = accepted
            self.unlisted = unlisted
            self.stale = stale
        }
    }
}

extension Rule.Fork.Review {
    public init(
        gaps: [Gap],
        differences: [Rule.Fork.Difference],
        matches: (Rule.Fork.Difference, Gap) -> Swift.Bool
    ) {
        self.init()
        var used: Swift.Set<Rule.Fork.Difference> = []
        for gap in gaps {
            let listed = differences.filter { matches($0, gap) }
            if listed.isEmpty {
                unlisted.append(gap)
            } else {
                accepted.append(gap)
                used.formUnion(listed)
            }
        }
        stale = differences.filter { !used.contains($0) }
    }
}
