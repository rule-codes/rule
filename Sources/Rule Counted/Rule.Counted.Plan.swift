public import Rule_Model

extension Rule.Counted {
    /// The values and counted calls of one library target's suite, and the declarations it wrote no call for.
    public struct Plan: Sendable, Hashable {
        public var values: [Value]
        public var calls: [Call]
        public var refusals: [Refusal]

        public init(values: [Value], calls: [Call], refusals: [Refusal]) {
            self.values = values
            self.calls = calls
            self.refusals = refusals
        }
    }
}

extension Rule.Counted.Plan {
    /// The plan without the named values and calls, and without every call and value that names a removed value.
    public func removing(values removed: Swift.Set<Swift.String>, calls failed: Swift.Set<Swift.String>) -> Self {
        var gone = removed
        var changed = true
        while changed {
            changed = false
            for value in values where !gone.contains(value.name) && value.uses.contains(where: gone.contains) {
                gone.insert(value.name)
                changed = true
            }
        }
        let kept = calls.filter { !failed.contains($0.test) && !$0.uses.contains(where: gone.contains) }
        let named = Swift.Set(kept.flatMap(\.uses))
        var needed = named
        for value in values.reversed() where needed.contains(value.name) { needed.formUnion(value.uses) }
        return .init(
            values: values.filter { !gone.contains($0.name) && needed.contains($0.name) },
            calls: kept,
            refusals: refusals
        )
    }
}
