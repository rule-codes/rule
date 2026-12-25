#if Command
    internal import Rule

    extension Rule.Trap {
        struct Summary: Hashable {
            var parameters: [Swift.String] = []
            var range: Interval?
            var key: Swift.String?
            var domain: Interval?
            var free: Swift.Set<Swift.String>?
            var fails = false
            var gives: Swift.Set<Relation> = []
            var holds: Swift.Set<Relation>?
            var refuted: Swift.Set<Relation>?
            var needs: Swift.Set<Relation>?
        }
    }

    extension Rule.Trap.Summary {
        static func renamed(_ key: Swift.String, _ name: (Swift.String) -> Swift.String?) -> Swift.String? {
            if Swift.Int128(key) != nil { return key }
            guard !key.contains("+"), !key.contains("-") else { return nil }
            let first = Swift.String(key.prefix { $0 != "." })
            guard let outer = name(first) else { return nil }
            let rest = key.dropFirst(first.count)
            return rest.isEmpty ? outer : Swift.Int128(outer) == nil && !outer.contains("+") && !outer.contains("-") ? "\(outer)\(rest)" : nil
        }

        static func of(_ outcomes: [Rule.Trap.Outcome], parameters: [Swift.String], needs: Swift.Set<Rule.Trap.Relation>?) -> Self {
            var summary = Self(parameters: parameters, needs: needs)
            let present = outcomes.filter { !$0.absent }
            summary.fails = present.count < outcomes.count
            let known = outcomes.filter(\.absent).map(\.holds)
            if !known.isEmpty, known.allSatisfy({ $0 != nil }) { summary.holds = known.reduce(into: []) { $0.formUnion($1 ?? []) } }
            guard let first = present.first else { return summary }
            let ranges = present.compactMap(\.range)
            if ranges.count == present.count { summary.range = ranges.dropFirst().reduce(ranges[0]) { $0.joined($1) } }
            if present.allSatisfy({ $0.key == first.key && $0.domain == first.domain }) {
                summary.key = first.key
                summary.domain = first.domain
            }
            let affirmed = present.filter { $0.truth != false }
            if let one = affirmed.first {
                summary.gives = affirmed.dropFirst().reduce(one.facts.union(one.holds ?? [])) { $0.intersection($1.facts.union($1.holds ?? [])) }
            }
            if outcomes.count == 1 {
                summary.holds = first.holds
                summary.refuted = first.refuted
                summary.free = first.free
            }
            return summary
        }
    }
#endif
