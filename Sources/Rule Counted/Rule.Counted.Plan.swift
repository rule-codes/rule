package import Rule

extension Rule.Counted {
    package struct Plan: Sendable, Hashable {
        package var values: [Value]
        package var calls: [Call]
        package var refusals: [Refusal]
        package var imports: [Swift.String]

        package init(values: [Value], calls: [Call], refusals: [Refusal], imports: [Swift.String] = []) {
            self.values = values
            self.calls = calls
            self.refusals = refusals
            self.imports = imports
        }
    }
}

extension Rule.Counted.Plan {
    package func removing(values removed: Swift.Set<Swift.String>, calls failed: Swift.Set<Swift.String>) -> Self {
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
            refusals: refusals,
            imports: imports
        )
    }
}
